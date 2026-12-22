import re
import unicodedata
from collections import Counter

from django.db.models import Q

from .models import BookChunk


def normalize_arabic(value):
    value = unicodedata.normalize("NFKC", value).lower()
    value = re.sub(r"[\u064B-\u065F\u0670]", "", value)
    value = value.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
    value = value.replace("ة", "ه").replace("ى", "ي")
    # Treat punctuation and Arabic question marks as word boundaries. Keeping
    # this consistent for both question and indexed text avoids searching for
    # tokens such as "الكتاب؟" which never occur in the book text.
    value = re.sub(r"[^\w\s]", " ", value, flags=re.UNICODE)
    return re.sub(r"\s+", " ", value).strip()


ARABIC_STOP_WORDS = {
    "ما", "ماذا", "من", "هو", "هي", "هل", "كيف", "لماذا", "اذكر",
    "اشرح", "عرف", "عدد", "في", "على", "عن", "الى", "منذ", "مع",
    "هذا", "هذه", "ذلك", "تلك", "الذي", "التي", "الكتاب", "الكتب",
    "درس", "صفحة", "السؤال", "الاجابه", "اجابه", "لي", "ماهي", "وما",
}
ENGLISH_STOP_WORDS = {
    "the", "and", "for", "what", "which", "who", "where", "when", "why",
    "how", "explain", "define", "describe", "tell", "about", "book", "books",
    "page", "answer", "does", "this", "that", "are", "is", "was", "were",
}


def find_relevant_chunks(question, limit=6):
    terms = [
        term for term in normalize_arabic(question).split()
        if len(term) > 2 and term not in ARABIC_STOP_WORDS | ENGLISH_STOP_WORDS
    ]
    terms = list(dict.fromkeys(terms))
    if not terms:
        return []

    query = Q()
    for term in terms:
        query |= Q(search_text__icontains=term)

    # Do not cap before relevance ranking: database ordering (book/page) is not
    # relevance ordering, so an early textbook could otherwise hide the answer.
    candidates = list(BookChunk.objects.filter(query).select_related("book"))

    def score(chunk):
        words = normalize_arabic(chunk.content).split()
        counts = Counter(words)
        matched_counts = {
            term: counts[term] + sum(
                count for word, count in counts.items()
                if len(term) >= 4 and word != term and term in word
            )
            for term in terms
        }
        matched = [term for term, count in matched_counts.items() if count]
        # Favor chunks covering more distinct query concepts, then term
        # frequency. This prevents a common word repeated many times from
        # outranking a passage that actually addresses the full question.
        return (
            len(matched),
            sum(min(matched_counts[term], 3) for term in matched),
            sum(matched_counts[term] for term in matched),
        )

    scored = sorted(
        candidates,
        key=score,
        reverse=True,
    )
    return [chunk for chunk in scored if score(chunk)[0] > 0][:limit]

