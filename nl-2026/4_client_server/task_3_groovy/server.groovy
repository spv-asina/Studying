import java.net.ServerSocket
import java.net.Socket
import java.net.InetSocketAddress
import java.nio.charset.StandardCharsets

class Route {
    String cidr
    String gateway
    long network
    long mask
    int prefix
    Route(String cidr, String gateway, long network, long mask, int prefix) {
        this.cidr = cidr
        this.gateway = gateway
        this.network = network
        this.mask = mask
        this.prefix = prefix
    }
}

class Routing {
    static long address(String text) {
        String[] parts = text.split('\\.', -1)
        if (parts.length != 4) throw new IllegalArgumentException('invalid_ipv4')
        long value = 0L
        for (String part : parts) {
            if (!(part ==~ /0|[1-9][0-9]{0,2}/)) throw new IllegalArgumentException('invalid_ipv4')
            int octet = Integer.parseInt(part)
            if (octet > 255) throw new IllegalArgumentException('invalid_ipv4')
            value = (value << 8) | octet
        }
        return value
    }

    static List<Route> load(String path) {
        List<String> lines = new File(path).readLines('UTF-8')
        if (lines.isEmpty() || lines[0] != 'network\tgateway') throw new IllegalArgumentException('invalid table header')
        List<Route> routes = []
        Set<String> seen = new HashSet<String>()
        for (int i = 1; i < lines.size(); i++) {
            String[] fields = lines[i].split('\t', -1)
            if (fields.length != 2) throw new IllegalArgumentException("invalid route at line ${i + 1}")
            String[] subnet = fields[0].split('/', -1)
            if (subnet.length != 2 || !(subnet[1] ==~ /0|[1-9][0-9]?/)) throw new IllegalArgumentException("invalid CIDR at line ${i + 1}")
            int prefix = Integer.parseInt(subnet[1])
            if (prefix > 32) throw new IllegalArgumentException("invalid prefix at line ${i + 1}")
            long network = address(subnet[0])
            long mask = prefix == 0 ? 0L : (0xffffffffL << (32 - prefix)) & 0xffffffffL
            if ((network & mask) != network) throw new IllegalArgumentException("host bits are set at line ${i + 1}")
            address(fields[1])
            if (!seen.add(fields[0])) throw new IllegalArgumentException("duplicate network at line ${i + 1}")
            routes.add(new Route(fields[0], fields[1], network, mask, prefix))
        }
        return routes
    }

    static String reply(List<Route> routes, String request) {
        String[] words = request.split(' ', -1)
        if (words.length != 2 || words[0] != 'LOOKUP') return 'ERROR expected_LOOKUP_ipv4'
        try {
            long value = address(words[1])
            Route best = null
            for (Route route : routes) {
                if ((value & route.mask) == route.network && (best == null || route.prefix > best.prefix)) best = route
            }
            return best == null ? 'NO_ROUTE' : "ROUTE ${best.cidr} gateway=${best.gateway}"
        } catch (IllegalArgumentException ignored) {
            return 'ERROR invalid_ipv4'
        }
    }

    static String readLine(Socket socket) {
        ByteArrayOutputStream data = new ByteArrayOutputStream()
        InputStream input = socket.getInputStream()
        long deadline = System.nanoTime() + 5_000_000_000L
        while (true) {
            long remaining = deadline - System.nanoTime()
            if (remaining <= 0) throw new IOException('read timeout')
            socket.setSoTimeout((int)Math.max(1L, remaining.intdiv(1_000_000L)))
            int value = input.read()
            if (value < 0) throw new EOFException('incomplete request')
            if (value == 10) break
            if (value > 127 || value == 0 || data.size() >= 256) throw new IOException('invalid request line')
            data.write(value)
        }
        String result = new String(data.toByteArray(), StandardCharsets.US_ASCII)
        return result.endsWith('\r') ? result.substring(0, result.length() - 1) : result
    }
}

try {
    if (args.length != 4) throw new IllegalArgumentException('usage: groovy server.groovy routes.tsv port request_count ready.txt')
    List<Route> routes = Routing.load(args[0])
    int port = Integer.parseInt(args[1])
    int count = Integer.parseInt(args[2])
    if (port < 0 || port > 65535 || count < 1 || count > 100) throw new IllegalArgumentException('invalid port or request count')
    ServerSocket listener = new ServerSocket()
    try {
        listener.setReuseAddress(true)
        listener.bind(new InetSocketAddress('127.0.0.1', port))
        listener.setSoTimeout(15000)
        new File(args[3]).setText(Integer.toString(listener.getLocalPort()), 'US-ASCII')
        println "READY port=${listener.getLocalPort()} routes=${routes.size()}"
        for (int i = 0; i < count; i++) {
            Socket socket = listener.accept()
            try {
                String response
                try {
                    response = Routing.reply(routes, Routing.readLine(socket))
                } catch (IOException ignored) {
                    response = 'ERROR incomplete_request'
                }
                socket.getOutputStream().write((response + '\n').getBytes(StandardCharsets.US_ASCII))
                socket.getOutputStream().flush()
                println response
            } finally {
                socket.close()
            }
        }
    } finally {
        listener.close()
    }
} catch (Exception error) {
    System.err.println('ERROR ' + error.getMessage())
    System.exit(1)
}
