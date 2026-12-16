from rest_framework import serializers
from .models import Conversation, ChatMessage


class ChatMessageSerializer(serializers.ModelSerializer):

    class Meta:
        model = ChatMessage

        fields = [
            'id',
            'role',
            'content',
            'created_at',
        ]

        read_only_fields = fields


# Serializes conversations and their associated messages.
class ConversationSerializer(serializers.ModelSerializer):

    # Includes all messages belonging to the conversation.
    messages = ChatMessageSerializer(many=True, read_only=True)

    class Meta:
        model = Conversation
        fields = [
            'id',
            'title',
            'is_pinned',
            'created_at',
            'updated_at',
            'messages',
        ]

        # Only database-generated fields and nested messages are read-only.
        read_only_fields = [
            'id',
            'created_at',
            'updated_at',
            'messages',
        ]