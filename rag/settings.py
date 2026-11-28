"""Runtime settings for the live Azure RAG scripts.

Every value can be overridden with an environment variable, so anyone who
deploys this repo into their own subscription points the scripts at their
own services without editing code:

    source scripts/lab_env.sh     # exports these from `terraform output`

The defaults match the original dev deployment (empty Terraform name_suffix).
"""

from __future__ import annotations

import os

OPENAI_ENDPOINT = os.getenv("NAKOBA_OPENAI_ENDPOINT", "https://oai-nakoba-dev.openai.azure.com/")
SEARCH_ENDPOINT = os.getenv("NAKOBA_SEARCH_ENDPOINT", "https://srch-nakoba-dev.search.windows.net")
SEARCH_INDEX = os.getenv("NAKOBA_SEARCH_INDEX", "nakoba-rag-dev")

EMBEDDING_DEPLOYMENT = os.getenv("NAKOBA_EMBEDDING_DEPLOYMENT", "text-embedding-3-large")
CHAT_DEPLOYMENT = os.getenv("NAKOBA_CHAT_DEPLOYMENT", "gpt-5-6-sol")

OPENAI_API_VERSION = os.getenv("NAKOBA_OPENAI_API_VERSION", "2024-10-21")

# Tenant used by AzureCliCredential. None = the tenant of your current `az login`.
TENANT_ID = os.getenv("AZURE_TENANT_ID") or None
