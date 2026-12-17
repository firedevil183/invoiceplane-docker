#!/bin/bash
set -euo pipefail

# InvoicePlane E-Invoice Templates Downloader
# Downloads additional e-invoice templates from the official repository

# Pinned to 'develop' branch (or replace 'develop' with a specific commit SHA for maximum security)
BRANCH="develop"
RAW_URL="https://githubusercontent.com{BRANCH}"
TEMPLATES_DIR="application/libraries/XMLtemplates"
CONFIGS_DIR="application/helpers/XMLconfigs"

echo "================================================"
echo "InvoicePlane E-Invoice Templates Downloader"
echo "================================================"
echo ""

# Check if running in InvoicePlane directory
if [ ! -d "$TEMPLATES_DIR" ] || [ ! -d "$CONFIGS_DIR" ]; then
    echo "Error: This script must be run from the InvoicePlane root directory"
    echo "Expected directories:"
    echo "  - $TEMPLATES_DIR"
    echo "  - $CONFIGS_DIR"
    exit 1
fi

# Helper function to download and verify files safely
download_file() {
    local url="$1"
    local dest="$2"
    local is_php="${3:-false}"
    local tmp_file
    tmp_file=$(mktemp)

    if ! curl -fsSL "$url" -o "$tmp_file"; then
        rm -f "$tmp_file"
        return 1
    fi

    # Basic sanity check: ensure PHP files actually start with <?php
    if [ "$is_php" = "true" ]; then
        if ! head -n 1 "$tmp_file" | grep -q "<?php"; then
            echo "  [ERROR] Downloaded file from $url is not valid PHP!"
            rm -f "$tmp_file"
            return 1
        fi
    fi

    mkdir -p "$(dirname "$dest")"
    mv "$tmp_file" "$dest"
    chmod 644 "$dest"
    if [ "$(id -u)" -eq 0 ] && id "www-data" >/dev/null 2>&1; then
        chown www-data:www-data "$dest"
    fi
    return 0
}

templates=(
    "Factur-X v1.0 (French)"
    "UBL 2.0 Example (Universal)"
    "ZUGFeRD v2.3 Extended (German)"
    "ZUGFeRD v2.3 Basic (German)"
    "ZUGFeRD v2.3 Basic WL (German)"
    "FacturaE v3.2 (Spanish)"
    "FatturaPA v1.2 (Italian)"
)

template_ids=(
    "facturxv10"
    "ublexamv20"
    "zugferdv23extended"
    "zugferdv23basic"
    "zugferdv23basicwl"
    "facturaev32"
    "fatturapav12"
)

echo "Available e-invoice templates:"
echo ""
for i in "${!templates[@]}"; do
    echo "$((i+1)). ${templates[$i]}"
done
echo "0. Exit"
echo ""

read -r -p "Select template to download (0-${#templates[@]}): " selection

if [ "$selection" = "0" ]; then
    echo "Exiting..."
    exit 0
fi

if [[ ! "$selection" =~ ^[0-9]+$ ]] || [ "$selection" -lt 1 ] || [ "$selection" -gt "${#templates[@]}" ]; then
    echo "Error: Invalid selection"
    exit 1
fi

idx=$((selection-1))
selected_template="${templates[$idx]}"
selected_id="${template_ids[$idx]}"

echo ""
echo "Selected: $selected_template"
echo "Downloading template files..."

needs_base_xml=false
template_file=""
config_file=""
additional_template_files=()

case "$selected_id" in
    "facturxv10")
        template_file="Facturxv10Xml.php"
        config_file="Facturxv10.php"
        needs_base_xml=true
        ;;
    "ublexamv20")
        template_file="Ublexamv20Xml.php"
        config_file="Ublexamv20.php"
        ;;
    "zugferdv23extended")
        template_file="Facturxv10Xml.php"
        config_file="Zugferdv23extended.php"
        needs_base_xml=true
        ;;
    "zugferdv23basic")
        template_file="Facturxv10Xml.php"
        config_file="Zugferdv23basic.php"
        needs_base_xml=true
        ;;
    "zugferdv23basicwl")
        template_file="Facturxv10Xml.php"
        config_file="Zugferdv23basicwl.php"
        needs_base_xml=true
        ;;
    "facturaev32")
        template_file="Facturaev32Xml.php"
        config_file="Facturaev32.php"
        additional_template_files=("Facturae/Constantes_4_0.php")
        ;;
    "fatturapav12")
        template_file="Fatturapav12Xml.php"
        config_file="Fatturapav12.php"
        ;;
    *)
        echo "Error: Unknown template ID"
        exit 1
        ;;
esac

# Download BaseXml.php if needed
if [ "$needs_base_xml" = true ]; then
    echo "  Checking for BaseXml.php dependency..."
    if download_file "$RAW_URL/application/libraries/XMLtemplates/BaseXml.php" "$TEMPLATES_DIR/BaseXml.php" "true"; then
        echo "  [OK] Downloaded BaseXml.php (required dependency)"
    else
        echo "  [ERROR] Failed to download BaseXml.php (required!)"
        exit 1
    fi
fi

# Download template file
echo "  Downloading $template_file..."
if download_file "$RAW_URL/application/libraries/XMLtemplates/$template_file" "$TEMPLATES_DIR/$template_file" "true"; then
    echo "  [OK] Downloaded $template_file"
else
    echo "  [ERROR] Failed to download $template_file"
    exit 1
fi

# Download additional template files if any
for extra_file in "${additional_template_files[@]}"; do
    echo "  Downloading additional file: $extra_file..."
    if download_file "$RAW_URL/application/libraries/XMLtemplates/$extra_file" "$TEMPLATES_DIR/$extra_file" "true"; then
        echo "  [OK] Downloaded $extra_file"
    else
        echo "  [WARN] Failed to download $extra_file (may be optional)"
    fi
done

# Download config file
echo "  Downloading $config_file..."
if download_file "$RAW_URL/application/helpers/XMLconfigs/$config_file" "$CONFIGS_DIR/$config_file" "true"; then
    echo "  [OK] Downloaded $config_file"
else
    echo "  [ERROR] Failed to download $config_file"
    exit 1
fi

# Download FatturaPA schema files if needed
if [ "$selected_id" = "fatturapav12" ]; then
    echo "  Downloading FatturaPA schema files..."
    for file in "Schema_del_file_xml_FatturaPA_versione_1.2.1.xsd" "xmldsig-core-schema.xsd"; do
        echo "    Downloading $file..."
        if download_file "$RAW_URL/application/libraries/XMLtemplates/fatturapa/$file" "$TEMPLATES_DIR/fatturapa/$file" "false"; then
            echo "    [OK] Downloaded $file"
        else
            echo "    [WARN] Failed to download $file (may cause validation errors)"
        fi
    done
fi

echo ""
echo "================================================"
echo "Installation complete! Template: $selected_template"
echo "================================================"
