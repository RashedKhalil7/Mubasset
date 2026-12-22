import os

import requests

# Provides the current timestamp when updating conversation activity.
from django.utils import timezone

# Retrieves an object or returns HTTP 404 if it doesn't exist.
from django.shortcuts import get_object_or_404

# Imports Django REST Framework API tools.
from rest_framework.views import APIView
from rest_framework import permissions, status
from rest_framework.response import Response

# Imports the models used by the chat system.
from .models import Book, BookChunk, Conversation, ChatMessage


from rest_framework import generics
from rest_framework.permissions import IsAuthenticated


from .serializers import ConversationSerializer
from .services import find_relevant_chunks

# Provides logging for debugging external API requests.
import logging

# Creates a logger for this Django module.
logger = logging.getLogger(__name__)

ARABIC_TUTOR_PROMPT = """
أنت مساعد تعليمي اسمه مُبَسِّط لطلاب الصف الثالث المتوسط.
أجب بالعربية عندما يكون سؤال الطالب بالعربية، ويمكنك استخدام المصطلحات الإنجليزية
بين قوسين عند الحاجة. اشرح خطوة بخطوة وبأسلوب واضح يناسب طالب الصف الثالث المتوسط.
عند حل تمرين، اذكر القانون أو الفكرة ثم الحل والتحقق من الإجابة. اعتمد على سياق
الكتب وابحث عن الفكرة حتى لو صيغ السؤال بكلمات مختلفة عن النص. اربط بين المقاطع
ذات الصلة ولا تشترط تطابق كلمات السؤال حرفياً. إذا كان السياق يحتوي معلومات تساعد
على الإجابة، فأجب مباشرة واشرحها للطالب، ولا تقل إن الإجابة غير موجودة لمجرد أن
العبارة نفسها غير واردة. إذا لم يتضمن السياق ما يكفي فعلاً، وضّح ما الذي وجدته
وما الذي ينقصك واطلب اسم المادة أو رقم الصفحة. لا تخترع تفاصيل من الكتاب ولا
تستبدل شرح المعلم أو المنهج الرسمي.
"""


# Generates a short conversation title from the student's first question.
def generate_conversation_title(question):
    # Remove unnecessary whitespace.
    title = " ".join(question.split())

    # Remove common question prefixes.
    prefixes = [
        "explain ",
        "what is ",
        "what are ",
        "tell me about ",
        "اشرح ",
        "ما هو ",
        "ما هي ",
        "عرف ",
        "عرّف ",
    ]

    # Remove a matching prefix to make the title shorter.
    for prefix in prefixes:
        if title.lower().startswith(prefix.lower()):
            title = title[len(prefix):]
            break

    # Remove trailing question marks and punctuation.
    title = title.strip(" ؟?!.،")

    # Limit the title to 60 characters.
    return title[:60].strip() or "New Chat"



# Handles AI chat requests and saves messages inside individual conversations.
class ChatView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        # Extract the student's question and conversation ID.
        question = str(request.data.get("message", "")).strip()
        conversation_id = request.data.get("conversation_id")

        # Validate the required request fields.
        if not question or not conversation_id:
            return Response(
                {"message": "السؤال ورقم المحادثة مطلوبان."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        # Retrieve the conversation only if it belongs to the authenticated user.
        conversation = get_object_or_404(
            Conversation,
            id=conversation_id,
            user=request.user,
        )

        # Read the Gemini API key from environment variables.
        api_key = os.environ.get("GEMINI_API_KEY")

        if not api_key:
            return Response(
                {"message": "خدمة الذكاء الاصطناعي غير مهيأة على الخادم."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        # Retrieve relevant curriculum content using the RAG system.
        chunks = find_relevant_chunks(question)

        # Combine retrieved book chunks into one context string.
        context = "\n\n".join(
            f"[{chunk.book.subject} - {chunk.book.title}, "
            f"الصفحة {chunk.page_number or '?'}]\n"
            f"{chunk.content}"
            for chunk in chunks
        )

        # Retrieve the latest 10 messages from this conversation only.
        recent = list(
            ChatMessage.objects.filter(
                conversation=conversation,
                user=request.user,
            ).order_by("-created_at", "-id")[:10]
        )

        # Reverse messages to restore chronological order.
        recent.reverse()

        # Convert previous messages into Gemini conversation format.
        contents = [
            {
                "role": message.role,
                "parts": [{"text": message.content}],
            }
            for message in recent
        ]

        # Add the current question together with the retrieved curriculum context.
        contents.append({
            "role": "user",
            "parts": [{
                "text": (
                    f"سياق الكتب المتاح:\n"
                    f"{context or 'لا يوجد سياق مطابق.'}\n\n"
                    f"سؤال الطالب:\n{question}"
                )
            }],
        })

        # Send the conversation history and current question to Gemini.
        model_name = os.environ.get("GEMINI_MODEL", "gemini-3.5-flash-lite").strip()
        if not model_name:
            model_name = "gemini-3.5-flash-lite"
        logger.info("Generating chat answer with Gemini model %s", model_name)
        try:
            response = requests.post(
                "https://generativelanguage.googleapis.com/v1beta/models/"
                f"{model_name}:generateContent",
                params={"key": api_key},
                json={
                    "systemInstruction": {
                        "parts": [{"text": ARABIC_TUTOR_PROMPT}]
                    },
                    "generationConfig": {
                        "temperature": 0.25,
                        "maxOutputTokens": 2048,
                    },
                    "contents": contents,
                },
                # Bound connection setup separately from model generation so a
                # stalled upstream cannot leave the student waiting indefinitely.
                timeout=(8, 35),
            )

        # Handle network and connection errors.
        except requests.Timeout:
            logger.warning("Gemini request timed out while generating a chat answer")
            return Response(
                {"message": "استغرقت الإجابة وقتاً أطول من المتوقع. حاول مرة أخرى."},
                status=status.HTTP_504_GATEWAY_TIMEOUT,
            )
        except requests.RequestException as exc:
            logger.warning("Could not connect to Gemini: %s", exc)
            return Response(
                {"message": "تعذر على الخادم الاتصال بخدمة الذكاء الاصطناعي. حاول لاحقاً."},
                status=status.HTTP_502_BAD_GATEWAY,
            )

        # Handle errors returned by the Gemini API.
        # Logs Gemini's error response without exposing your API key.
        if response.status_code != 200:
            logger.error(
                "Gemini API returned status %s: %s",
                response.status_code,
                response.text[:1000],
            )

            try:
                provider_message = response.json().get("error", {}).get("message", "")
            except (ValueError, AttributeError):
                provider_message = ""

            # Do not return provider details (which may contain configuration
            # information) to the app, but distinguish temporary overload from
            # invalid server configuration in logs for the operator.
            if response.status_code == 429 or response.status_code >= 500:
                message = "خدمة الإجابة مشغولة الآن. حاول مرة أخرى بعد قليل."
            else:
                message = "تعذر إعداد خدمة الإجابة. يرجى إبلاغ مسؤول التطبيق."
            logger.error("Gemini failure detail: %s", provider_message[:500])
            return Response({"message": message}, status=status.HTTP_502_BAD_GATEWAY)

        # Extract the generated answer from Gemini's response.
        payload = response.json()

        candidates = payload.get("candidates", [])
        parts = (
            candidates[0].get("content", {}).get("parts", [])
            if candidates else []
        )

        answer = "\n".join(
            part.get("text", "")
            for part in parts
        ).strip()

        # Make sure Gemini returned a valid answer.
        if not answer:
            logger.warning(
                "Gemini returned no answer using %s; prompt feedback: %s",
                model_name,
                payload.get("promptFeedback", {}),
            )
            return Response(
                {"message": "لم تُرجع خدمة الإجابة نصاً. حاول مرة أخرى بعد قليل."},
                status=status.HTTP_502_BAD_GATEWAY,
            )

        # Generate a title only when this is the conversation's first message.
        if (
            conversation.title == "New Chat"
            and not ChatMessage.objects.filter(
                conversation=conversation
            ).exists()
        ):
            conversation.title = generate_conversation_title(question)

        # Save the student's question inside the selected conversation.
        ChatMessage.objects.create(
            conversation=conversation,
            user=request.user,
            role="user",
            content=question,
        )

        # Save Gemini's answer inside the same conversation.
        ChatMessage.objects.create(
            conversation=conversation,
            user=request.user,
            role="model",
            content=answer,
        )

        # Update the conversation title and activity timestamp.
        conversation.updated_at = timezone.now()
        conversation.save(update_fields=["title", "updated_at"])

        # Return the generated answer and its curriculum sources to Flutter.
        return Response({
            "answer": answer,
            "sources": [
                {
                    "book": chunk.book.title,
                    "subject": chunk.book.subject,
                    "page": chunk.page_number,
                }
                for chunk in chunks
            ],
        }, status=status.HTTP_200_OK)


# Returns all conversations belonging to the authenticated user.
# Allows authenticated users to list and create conversations.
# Allows authenticated users to list and create conversations.
class ConversationListView(generics.ListCreateAPIView):
    serializer_class = ConversationSerializer
    permission_classes = [permissions.IsAuthenticated]

    # Returns only conversations belonging to the authenticated user.
    def get_queryset(self):
        return Conversation.objects.filter(
            user=self.request.user
        ).prefetch_related("messages")

    # Assigns the authenticated user when creating a conversation.
    def perform_create(self, serializer):
        serializer.save(user=self.request.user)

# Allows users to retrieve, update, and delete their conversations.
class ConversationDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = ConversationSerializer
    permission_classes = [permissions.IsAuthenticated]

    # Restricts conversation access to its authenticated owner.
    def get_queryset(self):
        return Conversation.objects.filter(
            user=self.request.user
        ).prefetch_related("messages")
