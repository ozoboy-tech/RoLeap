import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var proofResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RoleapProof") else { return }
    let channel = FlutterMethodChannel(name: "roleap/proof", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(nil); return }
      switch call.method {
      case "directory":
        do {
          let manager = FileManager.default
          var folder = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                       appropriateFor: nil, create: true).appendingPathComponent("Proofs")
          try manager.createDirectory(at: folder, withIntermediateDirectories: true,
                                      attributes: [.protectionKey: FileProtectionType.complete])
          var values = URLResourceValues()
          values.isExcludedFromBackup = true
          try folder.setResourceValues(values)
          result(folder.path)
        } catch { result(FlutterError(code: "directory", message: nil, details: nil)) }
      case "choose":
        let root = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
          .first(where: { $0.activationState == .foregroundActive })?.windows
          .first(where: { $0.isKeyWindow })?.rootViewController
        guard self.proofResult == nil, let root, root.presentedViewController == nil else {
          result(FlutterError(code: "busy", message: nil, details: nil))
          return
        }
        self.proofResult = result
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.jpeg, .png])
        picker.delegate = self
        root.present(picker, animated: !UIAccessibility.isReduceMotionEnabled)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    proofResult?(nil)
    proofResult = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let result = proofResult else { return }
    proofResult = nil
    guard let url = urls.first, url.isFileURL else { result(nil); return }
    DispatchQueue.global(qos: .userInitiated).async {
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      let data: Data?
      do {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        data = try file.read(upToCount: 8_388_609)
      } catch { data = nil }
      DispatchQueue.main.async {
        guard let data, data.count <= 8_388_608 else {
          result(FlutterError(code: "proof", message: nil, details: nil))
          return
        }
        result(FlutterStandardTypedData(bytes: data))
      }
    }
  }
}
