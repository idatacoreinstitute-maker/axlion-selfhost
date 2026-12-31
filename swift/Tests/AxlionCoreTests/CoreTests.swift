import XCTest
@testable import AxlionCore

final class CoreTests: XCTestCase {
    func testDefaultsHaveNoBrain() {
        let settings = AxlionSettings()
        XCTAssertEqual(settings.mode, .none)
        XCTAssertEqual(settings.ollamaModel, "mistral")
        XCTAssertEqual(settings.laneLabel, "no brain yet")
    }

    func testLaneLabels() {
        var settings = AxlionSettings()
        settings.mode = .ollama
        XCTAssertEqual(settings.laneLabel, "Local · mistral")
        settings.mode = .byok
        settings.byokModel = "gpt-4o-mini"
        XCTAssertEqual(settings.laneLabel, "BYOK · gpt-4o-mini")
    }

    func testEndpointNormalization() {
        XCTAssertEqual(
            Brain.normalizedEndpoint("https://api.openai.com/v1///"),
            "https://api.openai.com/v1"
        )
        XCTAssertEqual(
            Brain.normalizedEndpoint("  https://example.com/v1  "),
            "https://example.com/v1"
        )
    }

    func testOllamaBodyDoesNotStream() throws {
        let body = OllamaChatBody(
            model: "mistral",
            messages: [APIMessage(role: "user", content: "hi")]
        )
        let json = String(decoding: try JSONEncoder().encode(body), as: UTF8.self)
        XCTAssertTrue(json.contains("\"stream\":false"))
        XCTAssertTrue(json.contains("\"model\":\"mistral\""))
    }

    func testBYOKBodyCarriesModel() throws {
        let body = BYOKChatBody(
            model: "gpt-4o-mini",
            messages: [APIMessage(role: "user", content: "hi")]
        )
        let decoded = try JSONDecoder().decode(
            BYOKChatBody.self, from: JSONEncoder().encode(body)
        )
        XCTAssertEqual(decoded.model, "gpt-4o-mini")
        XCTAssertEqual(decoded.temperature, 0.6, accuracy: 0.0001)
    }

    func testHexRoundTrip() {
        let rgb = rgb(fromHex: "#FF8000")
        XCTAssertEqual(rgb.red, 1, accuracy: 0.001)
        XCTAssertEqual(rgb.green, 128.0 / 255.0, accuracy: 0.001)
        XCTAssertEqual(rgb.blue, 0, accuracy: 0.001)
        XCTAssertEqual(hexString(red: 1, green: 128.0 / 255.0, blue: 0), "#FF8000")
    }

    func testSettingsCodableRoundTrip() throws {
        var settings = AxlionSettings()
        settings.mode = .byok
        settings.byokModel = "llama-3.3-70b-versatile"
        let decoded = try JSONDecoder().decode(
            AxlionSettings.self, from: JSONEncoder().encode(settings)
        )
        XCTAssertEqual(decoded, settings)
    }

    func testNoBrainThrows() async {
        do {
            _ = try await Brain.chat(
                settings: AxlionSettings(),
                messages: [ChatMessage(role: "user", content: "hi")]
            )
            XCTFail("Expected noBrain error")
        } catch let error as AxlionError {
            XCTAssertEqual(error, .noBrain)
        } catch {
            XCTFail("Wrong error: \(error)")
        }
    }
}
