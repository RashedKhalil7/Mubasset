
from django.urls import path

# Import all API views used by the learning application.
from .views import (
    ChatView,
    ConversationListView,
    ConversationDetailView,
)

# Define URL routes for chat and conversation management.
urlpatterns = [
    # Handles sending messages to the AI assistant.
    path("chat/", ChatView.as_view(), name="learning-chat"),

    # Returns all conversations belonging to the authenticated user.
    path(
        "conversations/",
        ConversationListView.as_view(),
        name="conversation-list"
    ),

    # Retrieves or deletes a specific conversation.
    path(
        "conversations/<int:pk>/",
        ConversationDetailView.as_view(),
        name="conversation-detail"
    ),
]