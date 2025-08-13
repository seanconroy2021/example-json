#!/usr/bin/env bash

FOLDER_NAME="$1"
SCHEMA_FILE="$2"
TMP_DIR=$(mktemp -d)
TEMP_SCHEMA="$TMP_DIR/temp_schema.json"
VALIDATION_OUTPUT="$TMP_DIR/validation_output.txt"

echo "===JSON Validation Script==="
echo "Testing folder: $FOLDER_NAME"
echo "Schema file: $SCHEMA_FILE"

echo "Creating temporary schema file ..."
jq '
  .properties.valid = {
    "type": "boolean",
  }
  | .properties.description = {
    "type": "string",
  }
  | .required = ["valid", "description"] + (.required // [])' "$SCHEMA_FILE" >"$TEMP_SCHEMA"

JSON_FILES=$(find "$FOLDER_NAME" -name "*.json" -type f | sort)
if [ -z "$JSON_FILES" ]; then
	echo "No JSON files found in folder '$FOLDER_NAME'"
	exit 0
fi
echo "Found JSON files to validate:"
echo "$JSON_FILES"
echo ""

PASSED=0
FAILED=0
for json_file in $JSON_FILES; do
	echo "=== validating: $json_file ==="
	EXPECTED_VALID=$(jq -r '.valid' "$json_file")
	DESCRIPTION=$(jq -r '.description' "$json_file")
	echo "  expected result: $EXPECTED_VALID"
	echo "  description: $DESCRIPTION"
	if check-jsonschema --schemafile "$TEMP_SCHEMA" "$json_file" >"$VALIDATION_OUTPUT" 2>&1; then
		if [[ $EXPECTED_VALID == true ]]; then
			echo "  passed: File validates successfully expected valid true"
			echo "  validation output:"
			sed 's/^/    /' "$VALIDATION_OUTPUT"
			((PASSED++))
		else
			echo "  failed: File passed validation but expected valid false"
			echo "  validation output:"
			sed 's/^/    /' "$VALIDATION_OUTPUT"
			((FAILED++))
		fi
	else
		if [[ $EXPECTED_VALID == false ]]; then
			echo "  passed: File failed validation as expected valid false"
			echo "  validation errors:"
			sed 's/^/    /' "$VALIDATION_OUTPUT"
			((PASSED++))
		else
			echo "  failed: File failed validation but expected valid true"
			echo "  validation errors:"
			sed 's/^/    /' "$VALIDATION_OUTPUT"
			((FAILED++))
		fi
	fi
done

echo ""
echo "=== validation summary ==="
echo "passed: $PASSED and failed: $FAILED"
rm -rf "$TMP_DIR"
if [[ $FAILED -eq 0 ]]; then
	echo "all validations passed"
	exit 0
else
	echo "some validations failed"
	exit 1
fi
