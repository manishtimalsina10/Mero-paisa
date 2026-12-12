"""Object-storage abstraction so the backend never depends on a specific
provider. Swapping MinIO <-> Backblaze B2 <-> Cloudflare R2 <-> AWS S3 is a
config change (STORAGE_PROVIDER / STORAGE_ENDPOINT_URL), not a code change.
"""

import uuid
from abc import ABC, abstractmethod
from pathlib import Path

import boto3
from botocore.client import Config as BotoConfig

from app.core.config import settings


class StorageProvider(ABC):
    @abstractmethod
    def put(self, key: str, data: bytes, content_type: str) -> None: ...

    @abstractmethod
    def get(self, key: str) -> bytes: ...

    @abstractmethod
    def delete(self, key: str) -> None: ...


class LocalFilesystemStorage(StorageProvider):
    """Dev/test-only provider. Not suitable for production (no redundancy,
    no CDN, lives on a single disk)."""

    def __init__(self, base_path: str) -> None:
        self._base = Path(base_path)
        self._base.mkdir(parents=True, exist_ok=True)

    def _resolve(self, key: str) -> Path:
        path = (self._base / key).resolve()
        if self._base.resolve() not in path.parents and path != self._base.resolve():
            raise ValueError("Invalid storage key")
        return path

    def put(self, key: str, data: bytes, content_type: str) -> None:
        path = self._resolve(key)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def get(self, key: str) -> bytes:
        return self._resolve(key).read_bytes()

    def delete(self, key: str) -> None:
        path = self._resolve(key)
        path.unlink(missing_ok=True)


class S3CompatibleStorage(StorageProvider):
    def __init__(self) -> None:
        self._bucket = settings.storage_bucket
        self._client = boto3.client(
            "s3",
            endpoint_url=settings.storage_endpoint_url,
            aws_access_key_id=settings.storage_access_key,
            aws_secret_access_key=settings.storage_secret_key,
            region_name=settings.storage_region,
            config=BotoConfig(signature_version="s3v4"),
        )

    def put(self, key: str, data: bytes, content_type: str) -> None:
        self._client.put_object(Bucket=self._bucket, Key=key, Body=data, ContentType=content_type)

    def get(self, key: str) -> bytes:
        response = self._client.get_object(Bucket=self._bucket, Key=key)
        return response["Body"].read()

    def delete(self, key: str) -> None:
        self._client.delete_object(Bucket=self._bucket, Key=key)


def build_storage_key(user_id: uuid.UUID, filename: str) -> str:
    suffix = Path(filename).suffix
    return f"{user_id}/{uuid.uuid4()}{suffix}"


def get_storage_provider() -> StorageProvider:
    if settings.storage_provider == "s3":
        return S3CompatibleStorage()
    return LocalFilesystemStorage(settings.storage_local_path)
