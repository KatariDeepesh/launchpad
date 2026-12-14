import json
import os

import redis

REDIS_URL = os.getenv("REDIS_URL")
NOTES_LIST_KEY = "notes:list"
TTL_SECONDS = 60

# If REDIS_URL isn't set (e.g. in tests), caching is simply turned off.
_client = (
    redis.Redis.from_url(
        REDIS_URL,
        decode_responses=True,
        socket_connect_timeout=1,
        socket_timeout=1,
    )
    if REDIS_URL
    else None
)


def get_notes_list():
    """Return the cached notes list, or None on a cache miss or if Redis is unavailable."""
    if _client is None:
        return None
    try:
        data = _client.get(NOTES_LIST_KEY)
    except redis.RedisError:
        return None
    return json.loads(data) if data else None


def set_notes_list(notes):
    """Store the notes list in Redis for TTL_SECONDS. Failures are ignored."""
    if _client is None:
        return
    try:
        _client.setex(NOTES_LIST_KEY, TTL_SECONDS, json.dumps(notes))
    except redis.RedisError:
        pass


def invalidate_notes_list():
    """Remove the cached list so the next read comes from the database."""
    if _client is None:
        return
    try:
        _client.delete(NOTES_LIST_KEY)
    except redis.RedisError:
        pass
