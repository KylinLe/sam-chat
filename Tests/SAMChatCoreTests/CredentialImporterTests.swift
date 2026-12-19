import Testing

@testable import SAMChatCore

@Suite("CredentialImporter")
struct CredentialImporterTests {
    @Test func envFileWithExportQuotesAndComments() throws {
        let text = """
        # local credentials
        export DEEPSEEK_API_KEY="sk-deepseek-example"
        DEEPSEEK_BASE_URL = https://api.deepseek.com/v1 # endpoint
        DEEPSEEK_MODEL='deepseek-chat'
        """
        let imported = try CredentialImporter.parse(text: text, fileName: ".env")

        #expect(imported.apiKey == "sk-deepseek-example")
        #expect(imported.sourceKey == "DEEPSEEK_API_KEY")
        #expect(imported.providerID == "deepseek")
        #expect(imported.baseURL == "https://api.deepseek.com/v1")
        #expect(imported.model == "deepseek-chat")
    }

    @Test func jsonCredentialObject() throws {
        let text = """
        {
          "provider": "deepseek",
          "apiKey": "sk-json-example",
          "baseURL": "https://api.deepseek.com/v1",
          "model": "deepseek-reasoner"
        }
        """
        let imported = try CredentialImporter.parse(text: text, fileName: "credentials.json")

        #expect(imported.apiKey == "sk-json-example")
        #expect(imported.sourceKey == "apiKey")
        #expect(imported.providerID == "deepseek")
        #expect(imported.baseURL == "https://api.deepseek.com/v1")
        #expect(imported.model == "deepseek-reasoner")
    }

    @Test func jsonEnvStyle() throws {
        let imported = try CredentialImporter.parse(
            text: #"{"OPENAI_API_KEY":"sk-openai-example","OPENAI_MODEL":"gpt-example"}"#,
            fileName: "credentials.json"
        )

        #expect(imported.apiKey == "sk-openai-example")
        #expect(imported.providerID == "openai")
        #expect(imported.model == "gpt-example")
    }

    @Test func rejectsFileWithoutAPIKey() {
        expectThrows(CredentialImportError.noAPIKey) {
            try CredentialImporter.parse(text: "MODEL=abc", fileName: ".env")
        }
        expectThrows(CredentialImportError.emptyFile) {
            try CredentialImporter.parse(text: "", fileName: ".env")
        }
    }
}
