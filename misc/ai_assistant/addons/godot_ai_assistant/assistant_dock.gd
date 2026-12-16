@tool
extends VBoxContainer

const PROVIDERS := ["GitHub Models", "OpenAI", "Gemini"]
const PROVIDER_IDS := ["github_models", "openai", "gemini"]
const DEFAULT_MODELS := ["openai/gpt-4.1-mini", "gpt-4.1-mini", "gemini-2.5-flash"]
const PROVIDER_KEYS := [
	"GODOT_AI_GITHUB_MODELS_API_KEY",
	"GODOT_AI_OPENAI_API_KEY",
	"GODOT_AI_GEMINI_API_KEY",
]

var provider: OptionButton
var api_key_input: LineEdit
var model: LineEdit
var prompt: TextEdit
var include_selection: CheckBox
var send_button: Button
var status_label: Label
var response: RichTextLabel
var http_request: HTTPRequest
var pending_provider_id: String


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var title := Label.new()
	title.text = "Godot AI Assistant"
	title.add_theme_font_size_override("font_size", 18)
	add_child(title)

	var provider_label := Label.new()
	provider_label.text = "Provider"
	add_child(provider_label)

	provider = OptionButton.new()
	for provider_name in PROVIDERS:
		provider.add_item(provider_name)
	provider.item_selected.connect(_on_provider_selected)
	add_child(provider)

	var api_key_label := Label.new()
	api_key_label.text = "API key"
	add_child(api_key_label)

	api_key_input = LineEdit.new()
	api_key_input.placeholder_text = "Enter your provider API key"
	api_key_input.secret = true
	api_key_input.secret_character = "*"
	api_key_input.clear_button_enabled = true
	api_key_input.text_submitted.connect(_on_api_key_submitted)
	add_child(api_key_input)

	model = LineEdit.new()
	model.placeholder_text = "Model name"
	model.text = DEFAULT_MODELS[0]
	add_child(model)

	prompt = TextEdit.new()
	prompt.placeholder_text = "Ask a question about your selected code or project."
	prompt.custom_minimum_size = Vector2(0, 100)
	prompt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(prompt)

	include_selection = CheckBox.new()
	include_selection.text = "Include selected script text"
	include_selection.tooltip_text = "Only the selected text is sent; the rest of the script is not included."
	add_child(include_selection)

	send_button = Button.new()
	send_button.text = "Send"
	send_button.pressed.connect(_send_prompt)
	add_child(send_button)

	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status_label)

	response = RichTextLabel.new()
	response.bbcode_enabled = false
	response.fit_content = true
	response.scroll_active = true
	response.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(response)

	http_request = HTTPRequest.new()
	http_request.timeout = 90.0
	http_request.request_completed.connect(_on_request_completed)
	add_child(http_request)

	status_label.text = "Enter an API key above. Keys are not saved when Godot closes."


func _on_provider_selected(index: int) -> void:
	model.text = DEFAULT_MODELS[index]


func _on_api_key_submitted(_value: String) -> void:
	prompt.grab_focus()


func _send_prompt() -> void:
	var question := prompt.text.strip_edges()
	if question.is_empty():
		_set_status("Enter a prompt before sending.")
		return

	var provider_index := provider.selected
	var api_key := api_key_input.text.strip_edges()
	if api_key.is_empty():
		api_key = OS.get_environment(PROVIDER_KEYS[provider_index]).strip_edges()
	if api_key.is_empty():
		_set_status("Enter an API key above, or set %s before starting Godot." % PROVIDER_KEYS[provider_index])
		return

	var user_message := question
	if include_selection.button_pressed:
		var selected_text := _get_selected_script_text()
		if selected_text.is_empty():
			_set_status("Select script text in the Script editor, or turn off the selection option.")
			return
		user_message += "\n\nSelected script text:\n```\n%s\n```" % selected_text

	var model_name := model.text.strip_edges()
	if model_name.is_empty():
		_set_status("Enter a model name.")
		return

	var url: String
	var headers := PackedStringArray(["Content-Type: application/json"])
	var body: Dictionary
	match PROVIDER_IDS[provider_index]:
		"github_models":
			url = "https://models.github.ai/inference/chat/completions"
			headers.append("Authorization: Bearer %s" % api_key)
			body = {
				"model": model_name,
				"messages": [{"role": "user", "content": user_message}],
				"temperature": 0.2,
			}
		"openai":
			url = "https://api.openai.com/v1/chat/completions"
			headers.append("Authorization: Bearer %s" % api_key)
			body = {
				"model": model_name,
				"messages": [{"role": "user", "content": user_message}],
				"temperature": 0.2,
			}
		"gemini":
			url = "https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent" % model_name.uri_encode()
			headers.append("x-goog-api-key: %s" % api_key)
			body = {
				"contents": [{"parts": [{"text": user_message}]}],
				"generationConfig": {"temperature": 0.2},
			}

	var request_error := http_request.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if request_error != OK:
		_set_status("Could not start the request (error %d)." % request_error)
		return

	pending_provider_id = PROVIDER_IDS[provider_index]
	response.clear()
	send_button.disabled = true
	_set_status("Waiting for the provider…")


func _get_selected_script_text() -> String:
	var script_editor := EditorInterface.get_script_editor()
	var current_editor := script_editor.get_current_editor()
	if current_editor == null:
		return ""
	var text_edit := current_editor.get_base_editor() as CodeEdit
	if text_edit == null or not text_edit.has_selection():
		return ""
	return text_edit.get_selected_text()


func _on_request_completed(
	result: int,
	response_code: int,
	_response_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	send_button.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS:
		_set_status("The request failed (network result %d)." % result)
		return
	if response_code < 200 or response_code >= 300:
		_set_status("The provider returned HTTP %d. Check the provider, model, and API key." % response_code)
		return

	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		_set_status("The provider returned an invalid response.")
		return

	var answer := _extract_answer(parsed)
	if answer.is_empty():
		_set_status("The provider response did not contain an answer.")
		return

	response.text = answer
	_set_status("Response received. Review it before using any suggested code.")


func _extract_answer(payload: Dictionary) -> String:
	if pending_provider_id == "gemini":
		var candidates = payload.get("candidates", [])
		if candidates is Array and not candidates.is_empty():
			if candidates[0] is Dictionary:
				var content = candidates[0].get("content", {})
				if content is Dictionary:
					var parts = content.get("parts", [])
					if parts is Array:
						for part in parts:
							if part is Dictionary and part.get("text") is String:
								return part["text"]
		return ""

	var choices = payload.get("choices", [])
	if choices is Array and not choices.is_empty() and choices[0] is Dictionary:
		var message = choices[0].get("message", {})
		if message is Dictionary and message.get("content") is String:
			return message["content"]
	return ""


func _set_status(message: String) -> void:
	status_label.text = message
