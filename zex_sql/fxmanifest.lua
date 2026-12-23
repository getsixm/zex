-- zex_sql: the database (MariaDB / MySQL), with the same calls as oxmysql.
-- Works alone, without zexframework. Creates no table: each resource creates its own.
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'zex_sql'
description 'Database for SixM: the same calls as oxmysql'
version '1.1.0'

-- The scripts that ask for "oxmysql" (dependency, ensure, exports, @oxmysql/lib/MySQL.lua) come here.
-- A real oxmysql resource, if you have one, comes first.
provide 'oxmysql'

server_script 'server/main.lua'

files { 'lib/MySQL.lua' }
