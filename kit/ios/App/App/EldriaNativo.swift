import Capacitor
import Foundation
import Network
import UIKit

/// The game's screen: Capacitor's web view, with the game's own plugin registered.
/// CapacitorView.swift shows this instead of the plain CAPBridgeViewController.
class EldriaViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(EldriaNativoPlugin())
    }
    // Full screen (no status bar, the home bar hides) is set in App.swift: Capacitor's view
    // controller does not let a subclass change those.
}

/// What the Eldria page asks the iPhone app for (src/net/native.ts), the same calls as the
/// Android plugin (EldriaNativoPlugin.java):
/// a Wi-Fi room's server on this phone (start, send, stop; events open, data, close)
/// and opening a link outside the game (openUrl: the App Store or TestFlight page of a new version).
@objc(EldriaNativoPlugin)
public class EldriaNativoPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "EldriaNativoPlugin"
    public let jsName = "EldriaNativo"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "start", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "send", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stop", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openUrl", returnType: CAPPluginReturnPromise),
    ]

    /// Everything below runs on this queue, so the server's state needs no locks.
    private let queue = DispatchQueue(label: "eldria.sala")
    private var listener: NWListener?
    /// The one guest of the room.
    private var guest: NWConnection?
    private var startCall: CAPPluginCall?

    @objc func start(_ call: CAPPluginCall) {
        let port = call.getInt("port") ?? 47630
        queue.async {
            self.stopServer()
            let ip = EldriaNativoPlugin.lanAddress()
            if ip.isEmpty { call.resolve(["ip": ""]); return }
            guard let nwPort = NWEndpoint.Port(rawValue: UInt16(clamping: port)) else {
                call.reject("Porta inválida"); return
            }
            let ws = NWProtocolWebSocket.Options()
            ws.autoReplyPing = true
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
            do {
                let l = try NWListener(using: params, on: nwPort)
                self.listener = l
                self.startCall = call
                l.stateUpdateHandler = { [weak self] state in self?.listenerState(state, ip: ip) }
                l.newConnectionHandler = { [weak self] conn in self?.accept(conn) }
                l.start(queue: self.queue)
            } catch {
                call.reject("Não deu para abrir a sala: \(error.localizedDescription)")
            }
        }
    }

    @objc func send(_ call: CAPPluginCall) {
        let text = call.getString("text") ?? ""
        queue.async {
            if let g = self.guest, let data = text.data(using: .utf8) {
                let meta = NWProtocolWebSocket.Metadata(opcode: .text)
                let ctx = NWConnection.ContentContext(identifier: "texto", metadata: [meta])
                g.send(content: data, contentContext: ctx, isComplete: true, completion: .contentProcessed { _ in })
            }
            call.resolve()
        }
    }

    @objc func stop(_ call: CAPPluginCall) {
        queue.async {
            self.stopServer()
            call.resolve()
        }
    }

    @objc func openUrl(_ call: CAPPluginCall) {
        let text = call.getString("url") ?? ""
        if text.hasPrefix("https://"), let url = URL(string: text) {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        }
        call.resolve()
    }

    deinit { listener?.cancel(); guest?.cancel() }

    // MARK: - The room's server (on `queue`)

    private func listenerState(_ state: NWListener.State, ip: String) {
        switch state {
        case .ready:
            startCall?.resolve(["ip": ip]); startCall = nil
        case .failed(let error):
            startCall?.reject("Não deu para abrir a sala: \(error.localizedDescription)"); startCall = nil
            stopServer()
        default:
            break
        }
    }

    private func accept(_ conn: NWConnection) {
        if guest != nil { conn.cancel(); return } // the room is full
        guest = conn
        conn.stateUpdateHandler = { [weak self, weak conn] state in
            guard let self, let conn else { return }
            switch state {
            case .ready:
                self.notifyListeners("open", data: [:])
                self.receive(conn)
            case .failed, .cancelled:
                self.dropGuest(conn)
            default:
                break
            }
        }
        conn.start(queue: queue)
    }

    private func receive(_ conn: NWConnection) {
        conn.receiveMessage { [weak self] data, context, _, error in
            guard let self else { return }
            if error != nil { conn.cancel(); return }
            let meta = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
            if meta?.opcode == .close { conn.cancel(); return }
            if meta?.opcode == .text, conn === self.guest, let data, let text = String(data: data, encoding: .utf8) {
                self.notifyListeners("data", data: ["text": text])
            }
            self.receive(conn)
        }
    }

    private func dropGuest(_ conn: NWConnection) {
        guard conn === guest else { return }
        guest = nil
        notifyListeners("close", data: [:])
    }

    private func stopServer() {
        startCall = nil
        listener?.cancel(); listener = nil
        if let g = guest { guest = nil; g.cancel() }
    }

    /// This phone's address on the Wi-Fi (en0) or the hotspot it shares (bridge*), "" when it has none.
    static func lanAddress() -> String {
        var best = ""
        var bestScore = -1
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return "" }
        defer { freeifaddrs(list) }
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = p.pointee
            guard let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let flags = Int32(ifa.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }
            let name = String(cString: ifa.ifa_name)
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(cString: host)
            guard ip.hasPrefix("10.") || ip.hasPrefix("192.168.") || isPrivate172(ip) else { continue }
            // Wi-Fi first, then the phone's own hotspot; mobile data (pdp_ip) is not a LAN.
            let score = name == "en0" ? 3 : name.hasPrefix("bridge") ? 2 : name.hasPrefix("pdp_ip") ? -1 : 1
            if score > bestScore { bestScore = score; best = ip }
        }
        return bestScore < 0 ? "" : best
    }

    private static func isPrivate172(_ ip: String) -> Bool {
        let parts = ip.split(separator: ".")
        guard parts.count == 4, parts[0] == "172", let b = Int(parts[1]) else { return false }
        return (16...31).contains(b)
    }
}
