# Portolás állapota
A régi v3.50 teljes funkcionalitása átkerült (host + chroot + lib + bluelight-apps). A kiinduló kódot
egy konverter vágta modulokra; az egyetlen ismert eltérés: a heredoc-ok `put_file` hívásokká váltak.
Következő (paritás után): adatvezérelt extrák/csomaglisták, bemeneti validáció, felügyelet nélküli mód.
