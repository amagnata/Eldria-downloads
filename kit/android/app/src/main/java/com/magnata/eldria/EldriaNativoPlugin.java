package com.magnata.eldria;

import android.content.Intent;
import android.net.Uri;

import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

import org.java_websocket.WebSocket;
import org.java_websocket.handshake.ClientHandshake;
import org.java_websocket.server.WebSocketServer;

import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.NetworkInterface;
import java.util.Collections;

/**
 * What the Eldria page asks the Android app for (src/net/native.ts):
 * a Wi-Fi room's server on this phone (start, send, stop; events open, data, close)
 * and opening a link outside the game (openUrl: the new version's .apk).
 */
@CapacitorPlugin(name = "EldriaNativo")
public class EldriaNativoPlugin extends Plugin {

    private Server server;

    /** The room's server: one guest at a time. */
    private class Server extends WebSocketServer {
        private WebSocket guest;
        private PluginCall startCall;

        Server(int port, PluginCall call) {
            super(new InetSocketAddress(port));
            this.startCall = call;
            setReuseAddr(true);
        }

        @Override public void onStart() {
            PluginCall c = startCall; startCall = null;
            if (c != null) { JSObject r = new JSObject(); r.put("ip", lanAddress()); c.resolve(r); }
        }

        @Override public void onOpen(WebSocket conn, ClientHandshake handshake) {
            if (guest != null) { conn.close(1013, "sala cheia"); return; }
            guest = conn;
            notifyListeners("open", new JSObject());
        }

        @Override public void onMessage(WebSocket conn, String message) {
            if (conn != guest) return;
            JSObject d = new JSObject(); d.put("text", message);
            notifyListeners("data", d);
        }

        @Override public void onClose(WebSocket conn, int code, String reason, boolean remote) {
            if (conn != guest) return;
            guest = null;
            notifyListeners("close", new JSObject());
        }

        @Override public void onError(WebSocket conn, Exception ex) {
            PluginCall c = startCall; startCall = null;
            if (c != null) c.reject("Não deu para abrir a sala: " + ex.getMessage());
        }

        void sendToGuest(String text) {
            WebSocket g = guest;
            if (g != null && g.isOpen()) g.send(text);
        }
    }

    @PluginMethod
    public void start(PluginCall call) {
        stopServer();
        if (lanAddress().isEmpty()) { JSObject r = new JSObject(); r.put("ip", ""); call.resolve(r); return; }
        int port = call.getInt("port", 47630);
        server = new Server(port, call);
        server.start();
    }

    @PluginMethod
    public void send(PluginCall call) {
        Server s = server;
        if (s != null) s.sendToGuest(call.getString("text", ""));
        call.resolve();
    }

    @PluginMethod
    public void stop(PluginCall call) {
        stopServer();
        call.resolve();
    }

    @PluginMethod
    public void openUrl(PluginCall call) {
        String url = call.getString("url", "");
        if (url.startsWith("https://")) {
            Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            getContext().startActivity(i);
        }
        call.resolve();
    }

    /** "Fechar o jogo": the page saved first; the app leaves the screen and the recent apps. */
    @PluginMethod
    public void exit(PluginCall call) {
        stopServer();
        call.resolve();
        getActivity().runOnUiThread(() -> getActivity().finishAndRemoveTask());
    }

    @Override
    protected void handleOnDestroy() { stopServer(); }

    private void stopServer() {
        Server s = server;
        server = null;
        if (s != null) {
            try { s.stop(500); } catch (Exception ignored) { /* already stopped */ }
        }
    }

    /** This phone's address on the Wi-Fi (or a hotspot it shares), "" when it has none. */
    private static String lanAddress() {
        String best = "";
        int bestScore = -1;
        try {
            for (NetworkInterface ni : Collections.list(NetworkInterface.getNetworkInterfaces())) {
                if (!ni.isUp() || ni.isLoopback()) continue;
                String name = ni.getName();
                for (InetAddress a : Collections.list(ni.getInetAddresses())) {
                    if (!(a instanceof Inet4Address) || !a.isSiteLocalAddress()) continue;
                    // Wi-Fi (wlan) and the phone's own hotspot (ap/swlan) first; mobile data (rmnet) is not a LAN.
                    int score = name.startsWith("wlan") ? 3 : name.startsWith("ap") || name.startsWith("swlan") ? 2 : name.startsWith("rmnet") ? -1 : 1;
                    if (score > bestScore) { bestScore = score; best = a.getHostAddress(); }
                }
            }
        } catch (Exception ignored) { /* no network */ }
        return bestScore < 0 ? "" : best;
    }
}
