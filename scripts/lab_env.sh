#!/usr/bin/env bash
# Exports every value the lab steps need, read from your own Terraform outputs.
#
# Usage, from the repository root, in every new terminal:
#     source scripts/lab_env.sh
#
# Works in Linux/macOS bash and Windows Git Bash.

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  echo "Run this with 'source scripts/lab_env.sh' (not 'bash'), so the variables stay in your shell."
  exit 1
fi

# Git Bash: stop MSYS from rewriting /subscriptions/... resource IDs into Windows paths.
export MSYS_NO_PATHCONV=1

_nakoba_tf() { terraform -chdir=terraform output -raw "$1" 2>/dev/null; }

NAKOBA_SUFFIX="$(sed -nE 's/^[[:space:]]*name_suffix[[:space:]]*=[[:space:]]*"([a-z0-9]*)".*/\1/p' terraform/envs/dev.tfvars 2>/dev/null)"
export NAKOBA_SUFFIX

export RG="$(_nakoba_tf resource_group_name)"
export WS="$(_nakoba_tf workspace_name)"
export ENDPOINT_IDENTITY_ID="$(_nakoba_tf endpoint_identity_id)"
# Online endpoint names must be unique within an Azure region, so they carry your suffix too.
export ENDPOINT_NAME="nakoba-escalation-risk-ep${NAKOBA_SUFFIX:+-$NAKOBA_SUFFIX}"

export NAKOBA_OPENAI_ENDPOINT="$(_nakoba_tf openai_endpoint)"
export NAKOBA_SEARCH_ENDPOINT="$(_nakoba_tf search_endpoint)"
export NAKOBA_EMBEDDING_DEPLOYMENT="$(_nakoba_tf embedding_deployment_name)"
export NAKOBA_CHAT_DEPLOYMENT="$(_nakoba_tf chat_deployment_name)"
export AZURE_TENANT_ID="$(az account show --query tenantId -o tsv 2>/dev/null)"

echo "Nakoba lab environment"
echo "  NAKOBA_SUFFIX               = ${NAKOBA_SUFFIX:-<none>}"
echo "  RG                          = ${RG:-<missing>}"
echo "  WS                          = ${WS:-<missing>}"
echo "  ENDPOINT_NAME               = ${ENDPOINT_NAME}"
echo "  ENDPOINT_IDENTITY_ID        = ${ENDPOINT_IDENTITY_ID:-<missing>}"
echo "  NAKOBA_OPENAI_ENDPOINT      = ${NAKOBA_OPENAI_ENDPOINT:-<missing>}"
echo "  NAKOBA_SEARCH_ENDPOINT      = ${NAKOBA_SEARCH_ENDPOINT:-<missing>}"
echo "  NAKOBA_EMBEDDING_DEPLOYMENT = ${NAKOBA_EMBEDDING_DEPLOYMENT:-<missing>}"
echo "  NAKOBA_CHAT_DEPLOYMENT      = ${NAKOBA_CHAT_DEPLOYMENT:-<missing>}"
echo "  AZURE_TENANT_ID             = ${AZURE_TENANT_ID:-<missing: run az login>}"

if [ -z "$RG" ] || [ -z "$WS" ] || [ -z "$NAKOBA_OPENAI_ENDPOINT" ]; then
  echo
  echo "Some values are missing. Run 'terraform -chdir=terraform init -backend-config=envs/dev-backend.tfbackend'"
  echo "and 'terraform -chdir=terraform apply -var-file=envs/dev.tfvars' first (lab step 04)."
fi
unset -f _nakoba_tf
