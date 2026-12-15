import test from "node:test";
import assert from "node:assert/strict";

import { getProviderConfig, parseProviderAnswer } from "../review_pr.mjs";

test("builds authenticated request configurations for every provider", () => {
	const githubModels = getProviderConfig("github_models", "openai/gpt-4.1-mini", "models-key");
	assert.equal(githubModels.url, "https://models.github.ai/inference/chat/completions");
	assert.equal(githubModels.headers.Authorization, "Bearer models-key");
	assert.equal(githubModels.body.model, "openai/gpt-4.1-mini");

	const openai = getProviderConfig("openai", "gpt-4.1-mini", "openai-key");
	assert.equal(openai.url, "https://api.openai.com/v1/chat/completions");
	assert.equal(openai.headers.Authorization, "Bearer openai-key");

	const gemini = getProviderConfig("gemini", "gemini-2.5-flash", "gemini-key");
	assert.equal(gemini.url, "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent");
	assert.equal(gemini.headers["x-goog-api-key"], "gemini-key");
});

test("extracts provider response text", () => {
	assert.equal(
		parseProviderAnswer("openai", { choices: [{ message: { content: "OpenAI answer" } }] }),
		"OpenAI answer",
	);
	assert.equal(
		parseProviderAnswer("github_models", { choices: [{ message: { content: "Models answer" } }] }),
		"Models answer",
	);
	assert.equal(
		parseProviderAnswer("gemini", {
			candidates: [{ content: { parts: [{ text: "Gemini answer" }] } }],
		}),
		"Gemini answer",
	);
});

test("rejects missing credentials, models, and unsupported providers", () => {
	assert.throws(() => getProviderConfig("openai", "gpt-4.1-mini", ""), /Missing API key/);
	assert.throws(() => getProviderConfig("openai", "", "api-key"), /AI_MODEL/);
	assert.throws(() => getProviderConfig("other", "model", "api-key"), /Unsupported AI_PROVIDER/);
});
