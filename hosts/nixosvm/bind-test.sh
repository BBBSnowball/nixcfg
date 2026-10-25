nsupdate -k /etc/bind/keys/ddns-key.key -v <<EOF
server 127.0.0.1 8210
zone hs.$spaceDomain
update delete y.hs.$spaceDomain. A
update delete y.hs.$spaceDomain. TXT
update add y.hs.$spaceDomain. 300 IN A 1.1.1.11
update add y.hs.$spaceDomain. 300 IN TXT "abc"
send
EOF
