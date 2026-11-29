#!/usr/bin/env bash
# A listening port does not prove which application owns it.
if command -v ss >/dev/null 2>&1; then
    sockets=$(ss -H -lnt) || exit 1
elif command -v netstat >/dev/null 2>&1; then
    sockets=$(netstat -lnt) || exit 1
else
    printf 'Required command: ss (iproute2) or netstat (net-tools).\n' >&2
    exit 1
fi
# Absence is data, not an awk exit status: a parser failure must not look like
# four closed ports. Publish the report only after the whole parse succeeds.
report=$(awk '
    # ss -H starts records with LISTEN; netstat starts them with tcp/tcp6 and
    # ends them with LISTEN. Ignore headers, but reject any socket-shaped line
    # whose local address does not contain a valid TCP port.
    ($1 == "LISTEN" || $1 ~ /^tcp[46]?$/ || $NF == "LISTEN") {
        if (NF < 4) {
            failed = 1
            next
        }
        n = split($4, parts, ":")
        port = parts[n]
        if (port !~ /^[0-9]+$/ || port + 0 > 65535) {
            failed = 1
            next
        }
        listening[port] = 1
    }
    END {
        if (failed) exit 2
        count = split("80 22 25 21", ports, " ")
        for (i = 1; i <= count; i++)
            printf "TCP/%d is %slistening\n", ports[i], (ports[i] in listening) ? "" : "not "
    }
' <<< "$sockets") || {
    printf 'Failed to parse listening sockets.\n' >&2
    exit 1
}
printf '%s\n' "$report"
