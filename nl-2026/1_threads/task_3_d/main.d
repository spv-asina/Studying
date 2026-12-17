import std.stdio;
import std.string : split;
import std.conv : to;
import std.range : iota;
import std.parallelism : TaskPool;

struct Option {
    long price;
    long mass;
}

int main() {
    try {
        string input;
        foreach (line; stdin.byLineCopy()) {
            input ~= line ~ " ";
        }
        auto tokens = input.split();
        if (tokens.length < 2) throw new Exception("expected n, workers and n pairs");
        auto n = to!size_t(tokens[0]);
        auto workers = to!size_t(tokens[1]);
        if (n > 5000 || workers < 1 || workers > 32)
            throw new Exception("n must be 0..5000; workers must be 1..32");
        if (tokens.length != 2 + 2 * n) throw new Exception("wrong number of values");
        auto source = new Option[n];
        foreach (i; 0 .. n) {
            source[i] = Option(to!long(tokens[2 + 2 * i]), to!long(tokens[3 + 2 * i]));
            if (source[i].price < 0 || source[i].mass < 0)
                throw new Exception("price and mass must be nonnegative");
        }
        immutable options = source.idup;
        auto keep = new bool[n];
        auto pool = new TaskPool(workers);
        scope (exit) pool.finish();
        foreach (i; pool.parallel(iota(n))) {
            bool dominated = false;
            foreach (j; 0 .. n) {
                if (options[j].price <= options[i].price && options[j].mass <= options[i].mass
                    && (options[j].price < options[i].price || options[j].mass < options[i].mass)) {
                    dominated = true;
                    break;
                }
            }
            keep[i] = !dominated;
        }
        size_t retained = 0;
        foreach (value; keep) if (value) ++retained;
        writeln("kept=", retained);
        foreach (i; 0 .. n) {
            if (keep[i]) writeln(i + 1, " ", options[i].price, " ", options[i].mass);
        }
        return 0;
    } catch (Exception e) {
        stderr.writeln("error: ", e.msg);
        return 2;
    }
}
