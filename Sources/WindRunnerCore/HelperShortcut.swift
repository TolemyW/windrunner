import CoreGraphics
import Foundation

/// The helper shortcut used in Shortcuts mode. It takes `{"x","y","w","h"}` as JSON text, finds the
/// frontmost window, then moves and resizes it.
public enum HelperShortcut {
    /// Only whole numbers are written, so the text is safe to embed in AppleScript once quotes are escaped.
    public static func input(for frame: CGRect) -> String {
        "{\"x\":\(Int(frame.minX)),\"y\":\(Int(frame.minY)),\"w\":\(Int(frame.width)),\"h\":\(Int(frame.height))}"
    }

    /// An unsigned `.shortcut` file. macOS only imports it after `shortcuts sign`.
    public static func workflowData() throws -> Data {
        let dictionaryID = "D1C70000-0000-4000-8000-000000000001"
        let windowsID = "F14D0000-0000-4000-8000-000000000002"

        func attachment(_ value: [String: Any]) -> [String: Any] {
            ["Value": value, "WFSerializationType": "WFTextTokenAttachment"]
        }
        func number(_ key: String) -> [String: Any] {
            attachment([
                "Type": "ActionOutput", "OutputUUID": dictionaryID, "OutputName": "Dictionary",
                "Aggrandizements": [["Type": "WFDictionaryValueVariableAggrandizement", "DictionaryKey": key]],
            ])
        }
        func action(_ name: String, _ parameters: [String: Any]) -> [String: Any] {
            ["WFWorkflowActionIdentifier": "is.workflow.actions." + name, "WFWorkflowActionParameters": parameters]
        }
        let window = attachment(["Type": "ActionOutput", "OutputUUID": windowsID, "OutputName": "Windows"])

        let workflow: [String: Any] = [
            "WFWorkflowMinimumClientVersion": 900,
            "WFWorkflowMinimumClientVersionString": "900",
            "WFWorkflowIcon": ["WFWorkflowIconStartColor": 463_140_863, "WFWorkflowIconGlyphNumber": 59511],
            "WFWorkflowImportQuestions": [Any](),
            "WFWorkflowTypes": [Any](),
            "WFWorkflowInputContentItemClasses": ["WFStringContentItem"],
            "WFWorkflowOutputContentItemClasses": [Any](),
            "WFWorkflowHasOutputFallback": false,
            "WFWorkflowHasShortcutInputVariables": true,
            "WFWorkflowActions": [
                action("detect.dictionary", ["UUID": dictionaryID, "WFInput": attachment(["Type": "ExtensionInput"])]),
                action("filter.windows", [
                    "UUID": windowsID, "WFContentItemSortProperty": "Window Index",
                    "WFContentItemSortOrder": "Smallest First",
                    "WFContentItemLimitEnabled": true, "WFContentItemLimitNumber": 1.0,
                ]),
                action("movewindow", [
                    "WFWindow": window, "WFPosition": "Coordinates", "WFBringToFront": true,
                    "WFXCoordinate": number("x"), "WFYCoordinate": number("y"),
                ]),
                action("resizewindow", [
                    "WFWindow": window, "WFConfiguration": "Dimensions", "WFBringToFront": true,
                    "WFWidth": number("w"), "WFHeight": number("h"),
                ]),
            ],
        ]
        return try PropertyListSerialization.data(fromPropertyList: workflow, format: .binary, options: 0)
    }
}
