CREATE TABLE init_tls (value VARCHAR(16));
INSERT INTO init_tls SELECT @@global.have_ssl;
