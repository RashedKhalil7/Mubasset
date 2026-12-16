import io
import re
import shutil
import unicodedata
from pathlib import Path

from django.core.management.base import BaseCommand, CommandError

from learning.models import Book, BookChunk
from learning.services import normalize_arabic


class Command(BaseCommand):
    help = "Import PDF/text curriculum books from a directory into searchable chunks."

    def add_arguments(self, parser):
        parser.add_argument("directory", type=Path)
        parser.add_argument("--subject", help="Use one subject for every PDF instead of deriving it from filenames.")
        parser.add_argument("--grade", default="الثالث المتوسط")
        parser.add_argument("--chunk-words", type=int, default=180)
        parser.add_argument(
            "--no-ocr",
            action="store_true",
            help="Skip OCR and import only embedded PDF text.",
        )
        parser.add_argument(
            "--replace-directory",
            action="store_true",
            help="Delete indexed books whose source files are not present in this directory.",
        )

    def handle(self, *args, **options):
        directory = options["directory"]
        if not directory.is_dir():
            raise CommandError(f"Directory does not exist: {directory}")

        try:
            from pypdf import PdfReader
        except ImportError as exc:
            raise CommandError("Install pypdf with: pip install pypdf") from exc

        ocr_reader = None
        if not options["no_ocr"]:
            try:
                import fitz
                import pytesseract
                from PIL import Image
            except ImportError as exc:
                raise CommandError(
                    "OCR fallback needs PyMuPDF, pytesseract, and Pillow. "
                    "Install project requirements, then retry."
                ) from exc
            if not shutil.which("tesseract"):
                raise CommandError(
                    "OCR is needed for these PDFs, but Tesseract is not installed. "
                    "Install Tesseract with Arabic and English language data, then retry."
                )
            ocr_reader = (fitz, pytesseract, Image)

        files = sorted(path for path in directory.iterdir() if path.suffix.lower() == ".pdf")
        if not files:
            raise CommandError("No PDF files found in the directory.")

        filenames = {path.name for path in files}
        if options["replace_directory"]:
            Book.objects.exclude(source_filename__in=filenames).delete()

        total = 0
        ocr_pages = 0
        for file_index, path in enumerate(files, start=1):
            subject = options["subject"] or re.sub(
                r"[_\s]+third[_\s]+intermediate$", "", path.stem, flags=re.IGNORECASE
            ).replace("_", " ").strip()
            book, _ = Book.objects.update_or_create(
                source_filename=path.name,
                defaults={
                    "title": path.stem,
                    "subject": subject,
                    "grade": options["grade"],
                },
            )
            book.chunks.all().delete()
            reader = PdfReader(str(path))
            ocr_document = ocr_reader[0].open(str(path)) if ocr_reader else None
            page_count = len(reader.pages)
            self.stdout.write(
                f"[{file_index}/{len(files)}] {path.name}: {page_count} pages"
            )
            self.stdout.flush()
            for page_number, page in enumerate(reader.pages, start=1):
                self.stdout.write(
                    f"\r  page {page_number}/{page_count}; OCR pages so far: {ocr_pages}",
                    ending="",
                )
                self.stdout.flush()
                text = re.sub(r"\s+", " ", page.extract_text() or "").strip()
                if ocr_reader and not self._readable_embedded_text(text, path.stem):
                    ocr_pages += 1
                    fitz, pytesseract, image_module = ocr_reader
                    pixmap = ocr_document[page_number - 1].get_pixmap(
                        matrix=fitz.Matrix(1.5, 1.5), alpha=False
                    )
                    image = image_module.open(io.BytesIO(pixmap.tobytes("png")))
                    language = "eng" if "english" in path.stem.lower() else "ara"
                    try:
                        text = pytesseract.image_to_string(
                            image, lang=language, config="--oem 1 --psm 6", timeout=45
                        )
                    except RuntimeError as exc:
                        raise CommandError(
                            f"OCR timed out on {path.name}, page {page_number}. "
                            "Try a lower render resolution or inspect this PDF page."
                        ) from exc
                    finally:
                        image.close()
                    text = re.sub(r"\s+", " ", text).strip()
                words = text.split()
                size = options["chunk_words"]
                for start in range(0, len(words), size):
                    content = " ".join(words[start : start + size]).strip()
                    if content:
                        BookChunk.objects.create(
                            book=book,
                            page_number=page_number,
                            content=content,
                            search_text=normalize_arabic(content),
                        )
                        total += 1
            self.stdout.write("")
            self.stdout.flush()
            if ocr_document:
                ocr_document.close()
        self.stdout.write(
            self.style.SUCCESS(
                f"Imported {len(files)} books, {total} chunks, OCRed {ocr_pages} pages."
            )
        )

    @staticmethod
    def _readable_embedded_text(text, filename):
        """Detect scanned pages and broken custom-font text mappings."""
        letters = [character for character in text if character.isalpha()]
        if len(letters) < 20:
            return False

        if "english" in filename.lower():
            expected_letters = sum("a" <= character.lower() <= "z" for character in letters)
        else:
            expected_letters = sum(
                "ARABIC" in unicodedata.name(character, "") for character in letters
            )
        return expected_letters >= max(10, len(letters) * 0.12)
