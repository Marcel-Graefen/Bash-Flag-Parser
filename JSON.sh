#!/bin/bash

log_msg() {

  local type=""
  local message=""
  local betreff=""
  local description=""
  local output_var=""
  local function_strings=()
  local on_func_error=false

  # ----------------------
  # Argumente parsen
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -f|--function) function_strings+=("$2"); shift 2 ;;
      -t|--type) type="$2"; shift 2 ;;
      -m|--message) message="$2"; shift 2 ;;
      -b|--betreff) betreff="$2"; shift 2 ;;
      -d|--description) description="$2"; shift 2 ;;
      -o|--output) output_var="$2"; shift 2 ;;
      -e|--on-func-error) on_func_error=true; shift ;;
      *) echo "❌ Unknown option: $1" >&2; return 1 ;;
    esac
  done

  # ----------------------
  # Terminal-Ausgabe Info
  case "$type" in
    Info|info|INFO) echo "[INFO] $message" >&2 ;;
    Warning|warning|WARNING|Warn|warn|WARN) echo "⚠ [WARNING] $message" >&2 ;;
    Error|error|ERROR) echo "❌ [ERROR] $message" >&2 ;;
    Custom|custom|CUSTOM) echo "🎯 [CUSTOM] $message" >&2 ;;
    Debug|debug|DEBUG) echo "🔍 [DEBUG] $message" >&2 ;;
    Success|success|SUCCESS) echo "✅ [SUCCESS] $message" >&2 ;;
    *) echo "$message" >&2 ;;
  esac

  # ----------------------
  # Ergebnisse JSON initialisieren
  local results_json='{}'

  # ----------------------
  # Payload JSON erstellen
  local payload_json
  payload_json=$(jq -n \
    --arg type "$type" \
    --arg betreff "$betreff" \
    --arg message "$message" \
    --arg description "$description" \
    '{
       type: $type,
       betreff: $betreff,
       message: $message,
       description: $description
     }')

  # ----------------------
  # Funktionen nur ausführen, wenn welche übergeben wurden
  if [[ ${#function_strings[@]} -gt 0 ]]; then
    for func_string in "${function_strings[@]}"; do
      local func_name="${func_string%% *}"
      local func_params="${func_string#$func_name}"
      func_params="${func_params#" "}"

      # Prüfen, ob Funktion existiert
      if ! declare -f "$func_name" > /dev/null 2>&1; then
        echo "❌ ERROR: Function '$func_name' does not exist!" >&2
        continue
      fi

      # ----------------------
      # Neue param_json für jede Funktion
      declare -A param_json=()
      read -r -a params <<< "$func_params"
      local i=0
      local skip_next=false
      for (( idx=0; idx<${#params[@]}; idx++ )); do
        token="${params[$idx]}"
        if [[ "$skip_next" == true ]]; then
          skip_next=false
          continue
        fi
        if [[ "$token" == -* ]]; then
          key="$token"
          value="${params[$((idx+1))]}"
          param_json["$key"]="$value"
          skip_next=true
        else
          param_json["arg$i"]="$token"
          i=$((i+1))
        fi
      done

      # param_json_str sauber als echtes JSON-Objekt erstellen
      local param_json_str="{}"
      for k in "${!param_json[@]}"; do
        val="${param_json[$k]}"
        param_json_str=$(echo "$param_json_str" | jq --arg k "$k" --arg v "$val" '. + {($k): $v}')
      done
      # Payload hinzufügen
      param_json_str=$(echo "$param_json_str" | jq --argjson payload "$payload_json" '. + {payload: $payload}')

      # ----------------------
      # Funktion ausführen
      func_output=$("$func_name" "$param_json_str")
      func_return=$?

      # Versuche func_output als JSON zu parsen, sonst fallback auf String
      func_output_json=$(echo "$func_output" | jq . 2>/dev/null || jq -n --arg out "$func_output" '$out')

      # ----------------------
      # Callback vorbereiten
      results_json=$(jq --arg fn "$func_name" \
        'if .[$fn]==null then .[$fn]={"callback":[],"return":0} else . end' <<< "$results_json")

      # Parameter JSON in callback speichern (echtes JSON-Objekt)
      results_json=$(jq --arg fn "$func_name" --argjson obj "$param_json_str" --argjson rc "$func_return" \
        '.[$fn].callback = [$obj] | .[$fn].return = $rc' <<< "$results_json")

      # ----------------------
      # Terminalausgabe bei Fehler nur, wenn on_func_error=true
      if [[ $func_return -ne 0 && "$on_func_error" == "true" ]]; then
        error_obj=$(jq -n \
          --arg func "$func_name" \
          --argjson payload "$param_json_str" \
          --argjson output "$func_output_json" \
          --argjson rc "$func_return" \
          '{
            function: $func,
            payload: $payload,
            output: $output,
            return: $rc
          }')

        # Ausgabe
        echo "$error_obj" >&2

        # Sofortiger Abbruch
        [[ -n "$output_var" ]] && unset "$output_var"
        [[ -n "$output_var" ]] && declare -g "$output_var"="$results_json"
        exit $func_return
      fi
    done
  fi

  # ----------------------
  # Ergebnisse in Output-Variable speichern (global)
  if [[ -n "$output_var" ]]; then
    unset "$output_var"
    declare -g "$output_var"="$results_json"
  fi

  return 0
  
}

# ----------------------
# Beispiel-Funktion
bar() {
  local payload="$1"
  echo "$payload"   # Ausgabe als JSON
  return 5
}

# ----------------------
# Beispiel-Aufruf
unset result_json
log_msg \
  -t Info \
  -m "Hallo Welt" \
  -b "Testbetreff" \
  -f "bar Extra2" \
  -o result_json \
  -e

# JSON ausgeben
echo "$result_json" | jq .
