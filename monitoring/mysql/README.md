# check_mysql_table_status.py

A Nagios-compatible plugin to check MySQL table statistics (rows, data length, index length).

This is a Python 3 port of the legacy `checkMySQLTableStatus.py`.

## Examples

Check average data length with warning/critical thresholds:

```bash
./check_mysql_table_status.py -u myuser -p mypass -m data_length -w 1G -c 2G -A
```

Check specific tables:

```bash
./check_mysql_table_status.py -u myuser -p mypass -m rows -t mydb.mytable,otherdb.other_table
```
