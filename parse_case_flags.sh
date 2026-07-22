
#!/bin/bash

# Global defaults
: "${SHOW_LOG_IN_TERMINAL:=true}"   # steuert, ob Meldungen im Terminal angezeigt werden
: "${SHOW_WARNING:=true}"           # steuert, ob WARNINGS angezeigt werden
: "${LOG_ON_ERROR_EXIT:=false}"     # steuert, ob ERROR ein exit auslöst oder nur return

log_msg() {
  # Variablen für Parameter
  local type=""
  local function_strings=()
  local message=""
  local betreff=""
  local description=""
  local error_code=0
  local exit_on_error=false
  local output_var=""

  # Parse arguments
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -f|--function)
        function_strings+=("$2")
        shift 2
        ;;
      -t|--type)           type="$2"; shift 2 ;;
      -m|--message)        message="$2"; shift 2 ;;
      -b|--betreff)        betreff="$2"; shift 2 ;;
      -d|--description)    description="$2"; shift 2 ;;
      -c|--error_code)     error_code="$2"; shift 2 ;;
      -x|--exit)           exit_on_error=true; shift ;;
      -o|--output)         output_var="$2"; shift 2 ;;
      *)                   echo "❌ Unknown option: $1" >&2; return 1 ;;
    esac
  done

  # Terminal Ausgabe
  case "$type" in
    Info|info|INFO)        echo "[INFO] $message" >&2 ;;
    Warning|warning|WARNING|Warn|warn|WARN)     echo "⚠ [WARNING] $message" >&2 ;;
    Error|error|ERROR)       echo "❌ [ERROR] $message" >&2 ;;
    Custom|custom|CUSTOM)      echo "🎯 [CUSTOM] $message" >&2 ;;
    Debug|debug|DEBUG)       echo "🔍 [DEBUG] $message" >&2 ;;
    Success|success|SUCCESS)     echo "✅ [SUCCESS] $message" >&2 ;;
    *)           echo "$message" >&2 ;;
  esac

  # Funktionen verarbeiten
  if [[ ${#function_strings[@]} -gt 0 ]]; then
    for func_string in "${function_strings[@]}"; do
      # Funktionsname und Parameter trennen
      local func_name="${func_string%% *}"
      local func_params="${func_string#$func_name}"
      func_params="${func_params#" "}"  # Leading space entfernen

      # Prüfen ob Funktion existiert
      if ! declare -f "$func_name" > /dev/null 2>&1; then
        echo "❌ ERROR: Function '$func_name' does not exist!" >&2
        continue
      fi

      # Payload mit Standard-Parametern
      declare -A payload=()
      [[ -n "$type" ]] && payload["type"]="$type"
      [[ -n "$betreff" ]] && payload["betreff"]="$betreff"
      [[ -n "$message" ]] && payload["message"]="$message"
      [[ -n "$description" ]] && payload["description"]="$description"
      [[ -n "$error_code" ]] && payload["error_code"]="$error_code"

      local payload_str="$(declare -p payload)"

      # Funktion aufrufen: Ihre Parameter + unser Payload als letztes
      local func_output
      local func_return
      if [[ -n "$func_params" ]]; then
        func_output=$("$func_name" $func_params "$payload_str")
        func_return=$?
      else
        func_output=$("$func_name" "$payload_str")
        func_return=$?
      fi

      # Output in gewünschte Variable speichern
      if [[ -n "$output_var" ]]; then
        declare -g "$output_var"="$func_output"
      fi

      # Return Code der Funktion SOFORT behandeln
      if [[ $func_return -ne 0 ]]; then
        if [[ "$exit_on_error" == "true" ]]; then
          exit $func_return
        else
          return $func_return
        fi
      fi
    done
  fi

  # Exit oder Return bei Error (nur für unsere eigenen Errors)
  if [[ "$type" == "ERROR" ]]; then
    if [[ "$exit_on_error" == "true" ]]; then
      exit $error_code
    else
      return $error_code
    fi
  fi

  return 0
}

Noch zu machen:

- Output => für jede funktion seperat Array im array oder wenn das nicht geht JSON
  - 1 => echo
  - 2 => return code

- Terminal Ausgaben Regel aller DEBUG|INFO|WARNING|ERROR|VERBOSE
  - GLOBALE VARIABLEN & Funktions FLAGS eins von beiden soll das andere überschreiben können
