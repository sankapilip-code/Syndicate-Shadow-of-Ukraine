import java.io.IOException;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetSocketAddress;
import java.net.SocketAddress;
import java.net.SocketTimeoutException;
import java.nio.ByteBuffer;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

/**
 * Посередник для спільної гри: господар отримує короткий код, друг його вводить, а пакети гри йдуть через сервер.
 * Один UDP-порт, жодних файлів і бібліотек. Запуск: java -jar relay.jar 24566
 * Або всередині іншої програми на Java: -javaagent:relay.jar=24566
 *
 * Пакети посередника починаються з SHR1 і літери. Решта: дані гри, їх лише пересилаємо між парою гравців.
 * Відповідь ніколи не довша за запит, а кімнату чи вхід отримує лише той, хто повернув cookie,
 * тож сервер не можна змусити засипати пакетами чужу адресу.
 */
public class Relay implements Runnable {
    static final byte[] MAGIC = {'S', 'H', 'R', '1'};
    static final int ASK = 40;               // довжина кожного запиту
    static final String ABC = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
    static final int MAX_ROOMS = 100, ROOMS_PER_IP = 5, GUESTS = 6;
    static final int ROOM_LIFE = 60000, LINK_LIFE = 30000;
    static final int BYTES_PER_SEC = 400000; // на одного друга в один бік
    static final int MISSES = 15;            // невдалих кодів за хвилину з однієї адреси

    static class Room {
        String code;
        long key, seen;
        SocketAddress host;
        Map<Integer, Link> links = new HashMap<>();
    }

    static class Link {
        int id;
        Room room;
        SocketAddress guest, tunnel;
        long seen, second;
        int bytesIn, bytesOut;
    }

    final int port;
    final SecureRandom random = new SecureRandom();
    final byte[] secret = new byte[16];
    final Map<String, Room> rooms = new HashMap<>();
    final Map<Long, Room> byKey = new HashMap<>();
    final Map<SocketAddress, Link> links = new HashMap<>();
    final Map<String, Integer> misses = new HashMap<>();
    DatagramSocket socket;
    MessageDigest sha;
    int nextLink = 1;
    long swept, minute;

    Relay(int port) { this.port = port; random.nextBytes(secret); }

    public static void main(String[] args) { new Relay(readPort(args.length > 0 ? args[0] : "")).run(); }

    public static void premain(String args) {
        Thread t = new Thread(new Relay(readPort(args)), "syndicate-relay");
        t.setDaemon(true);
        t.start();
    }

    static int readPort(String s) {
        try { return Integer.parseInt(s.trim()); } catch (RuntimeException e) { return 24566; }
    }

    static void log(String s) { System.out.println("[syndicate-relay] " + s); }

    public void run() {
        try {
            sha = MessageDigest.getInstance("SHA-256");
            socket = new DatagramSocket(port);
            socket.setSoTimeout(1000);
            socket.setReceiveBufferSize(1 << 20);
        } catch (Exception e) {
            log("UDP port " + port + " is not available: " + e.getMessage());
            return;
        }
        log("ready, UDP port " + port);
        byte[] buf = new byte[2048];
        while (true) {
            try {
                DatagramPacket p = new DatagramPacket(buf, buf.length);
                try {
                    socket.receive(p);
                    handle(buf, p.getLength(), (InetSocketAddress) p.getSocketAddress());
                } catch (SocketTimeoutException ignored) { }
                long now = now();
                if (now - swept > 1000) { swept = now; sweep(now); }
            } catch (IOException | RuntimeException e) { // один поганий пакет не зупиняє сервер
                log("skipped a packet: " + e);
            }
        }
    }

    static long now() { return System.nanoTime() / 1000000L; }

    void handle(byte[] b, int n, InetSocketAddress from) throws IOException {
        if (n >= 5 && b[0] == MAGIC[0] && b[1] == MAGIC[1] && b[2] == MAGIC[2] && b[3] == MAGIC[3]) {
            if (n == ASK) ask(b, from);
            return;
        }
        Link l = links.get(from);
        if (l == null || l.tunnel == null) return;
        long now = now();
        if (now - l.second > 1000) { l.second = now; l.bytesIn = l.bytesOut = 0; }
        boolean in = from.equals(l.guest);
        if (in) l.seen = now;
        if ((in ? (l.bytesIn += n) : (l.bytesOut += n)) > BYTES_PER_SEC) return;
        socket.send(new DatagramPacket(b, n, in ? l.tunnel : l.guest));
    }

    void ask(byte[] b, InetSocketAddress from) throws IOException {
        byte[] cookie = cookie(from);
        if (!Arrays.equals(cookie, Arrays.copyOfRange(b, 5, 13))) { answer(from, 'C', cookie); return; }
        ByteBuffer in = ByteBuffer.wrap(b, 13, ASK - 13);
        switch (b[4]) {
            case 'H': host(from, in.getLong()); break;
            case 'J': byte[] code = new byte[5]; in.get(code); join(from, new String(code, "US-ASCII")); break;
            case 'T': tunnel(from, in.getLong(), in.getInt()); break;
            case 'Q': close(byKey.get(in.getLong())); break;
            default:
        }
    }

    void host(InetSocketAddress from, long key) throws IOException {
        Room r = byKey.get(key);
        if (r == null) {
            int mine = 0;
            for (Room o : rooms.values()) if (ip(o.host).equals(ip(from))) mine++;
            if (rooms.size() >= MAX_ROOMS || mine >= ROOMS_PER_IP) { answer(from, 'F', new byte[0]); return; }
            r = new Room();
            r.key = key;
            do {
                StringBuilder s = new StringBuilder();
                for (int i = 0; i < 5; i++) s.append(ABC.charAt(random.nextInt(ABC.length())));
                r.code = s.toString();
            } while (rooms.containsKey(r.code));
            rooms.put(r.code, r);
            byKey.put(key, r);
            log("room opened, rooms: " + rooms.size());
        }
        r.host = from;
        r.seen = now();
        answer(from, 'R', r.code.getBytes("US-ASCII"));
        for (Link l : r.links.values()) if (l.tunnel == null) tellHost(l, 'G');
    }

    void join(InetSocketAddress from, String code) throws IOException {
        Integer bad = misses.get(ip(from));
        if (bad != null && bad >= MISSES) { answer(from, 'F', new byte[0]); return; }
        Room r = rooms.get(code);
        if (r == null) {
            misses.merge(ip(from), 1, Integer::sum);
            answer(from, 'N', new byte[0]);
            return;
        }
        Link l = links.get(from);
        if (l != null && l.room != r) { drop(l); l = null; }
        if (l == null) {
            if (r.links.size() >= GUESTS) { answer(from, 'F', new byte[0]); return; }
            l = new Link();
            l.id = nextLink++;
            l.room = r;
            l.guest = from;
            r.links.put(l.id, l);
            links.put(from, l);
        }
        l.seen = now();
        if (l.tunnel != null) answer(from, 'K', new byte[0]);
        else tellHost(l, 'G');
    }

    // Господар відкрив окремий шлях для цього друга
    void tunnel(InetSocketAddress from, long key, int id) throws IOException {
        Room r = byKey.get(key);
        Link l = r == null ? null : r.links.get(id);
        if (l == null) { answer(from, 'X', ByteBuffer.allocate(4).putInt(id).array()); return; }
        if (l.tunnel == null) {
            l.tunnel = from;
            links.put(from, l);
            answer(l.guest, 'K', new byte[0]);
            log("friend joined, players through the server: " + links.size());
        }
        if (from.equals(l.tunnel)) answer(from, 'K', new byte[0]);
    }

    void tellHost(Link l, char what) throws IOException { answer(l.room.host, what, ByteBuffer.allocate(4).putInt(l.id).array()); }

    void answer(SocketAddress to, char kind, byte[] data) throws IOException {
        byte[] out = new byte[5 + data.length];
        System.arraycopy(MAGIC, 0, out, 0, 4);
        out[4] = (byte) kind;
        System.arraycopy(data, 0, out, 5, data.length);
        socket.send(new DatagramPacket(out, out.length, to));
    }

    byte[] cookie(InetSocketAddress a) {
        sha.update(secret);
        sha.update(a.getAddress().getAddress());
        return Arrays.copyOf(sha.digest(new byte[]{(byte) (a.getPort() >> 8), (byte) a.getPort()}), 8);
    }

    static String ip(SocketAddress a) { return ((InetSocketAddress) a).getAddress().getHostAddress(); }

    void drop(Link l) throws IOException {
        l.room.links.remove(l.id);
        links.remove(l.guest);
        if (l.tunnel != null) links.remove(l.tunnel);
        tellHost(l, 'X');
    }

    void close(Room r) throws IOException {
        if (r == null) return;
        for (Link l : new ArrayList<>(r.links.values())) drop(l);
        rooms.remove(r.code);
        byKey.remove(r.key);
        log("room closed, rooms: " + rooms.size());
    }

    void sweep(long now) throws IOException {
        if (now - minute > 60000) { minute = now; misses.clear(); }
        for (Link l : new ArrayList<>(links.values())) if (now - l.seen > LINK_LIFE && l.room.links.containsKey(l.id)) drop(l);
        for (Room r : new ArrayList<>(rooms.values())) if (now - r.seen > ROOM_LIFE) close(r);
    }
}
