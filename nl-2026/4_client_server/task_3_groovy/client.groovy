import java.net.Socket
import java.net.InetSocketAddress
import java.nio.charset.StandardCharsets

try {
    if (args.length != 2) throw new IllegalArgumentException('usage: groovy client.groovy port ipv4')
    int port = Integer.parseInt(args[0])
    if (port < 1 || port > 65535 || args[1].find(/[\s\x00]/)) throw new IllegalArgumentException('invalid arguments')
    Socket socket = new Socket()
    int code = 0
    try {
        socket.connect(new InetSocketAddress('127.0.0.1', port), 5000)
        socket.setSoTimeout(5000)
        socket.getOutputStream().write(('LOOKUP ' + args[1] + '\n').getBytes(StandardCharsets.US_ASCII))
        socket.getOutputStream().flush()
        BufferedReader reader = new BufferedReader(new InputStreamReader(socket.getInputStream(), StandardCharsets.US_ASCII))
        String reply = reader.readLine()
        if (reply == null) throw new IOException('server closed without response')
        println reply
        code = reply.startsWith('ERROR ') ? 2 : 0
    } finally {
        socket.close()
    }
    System.exit(code)
} catch (Exception error) {
    System.err.println('ERROR ' + error.getMessage())
    System.exit(1)
}
