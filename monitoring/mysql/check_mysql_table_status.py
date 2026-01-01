#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Check MySQL table status.

This is a Python 3 port of the legacy Tart Monitoring plugin.

Modes used to check different values of tables. Multiple values can be given comma separated to modes and limits.
K for 10**3, M for 10**6, G for 10**9, T for 10**12 units can be used for limits.
"""

from __future__ import annotations

import os
import sys
from dataclasses import dataclass
from typing import Dict, Iterable, List, Optional, Sequence, Tuple


class Value:
    """Parses values possibly suffixed with K/M/G/T and supports numeric comparisons."""

    __slots__ = ("_int", "_unit")

    def __init__(self, value: str | int | float):
        s = str(value)
        if s[-1:] in ("K", "M", "G", "T"):
            self._int = int(s[:-1])
            self._unit = s[-1:]
        else:
            self._int = int(float(s))
            self._unit = None

    def __str__(self) -> str:
        # Preserve explicit unit if provided.
        if self._unit:
            return f"{self._int}{self._unit}"
        n = int(self)
        if n > 10**12:
            return f"{round(n / 10**12):.0f}T"
        if n > 10**9:
            return f"{round(n / 10**9):.0f}G"
        if n > 10**6:
            return f"{round(n / 10**6):.0f}M"
        if n > 10**3:
            return f"{round(n / 10**3):.0f}K"
        return str(n)

    def __int__(self) -> int:
        if self._unit == "K":
            return self._int * 10**3
        if self._unit == "M":
            return self._int * 10**6
        if self._unit == "G":
            return self._int * 10**9
        if self._unit == "T":
            return self._int * 10**12
        return self._int

    def _cmp_key(self) -> int:
        return int(self)

    def __lt__(self, other: "Value") -> bool:
        return self._cmp_key() < int(other)

    def __le__(self, other: "Value") -> bool:
        return self._cmp_key() <= int(other)

    def __gt__(self, other: "Value") -> bool:
        return self._cmp_key() > int(other)

    def __ge__(self, other: "Value") -> bool:
        return self._cmp_key() >= int(other)

    def __eq__(self, other: object) -> bool:
        if not isinstance(other, Value):
            return False
        return self._cmp_key() == int(other)


@dataclass(frozen=True)
class Table:
    schema: str
    name: str
    attribute_values: Dict[str, Value]

    def __str__(self) -> str:
        return f"{self.schema}.{self.name}"

    def get_attribute(self, name: str) -> Optional[Value]:
        return self.attribute_values.get(name)


class Database:
    def __init__(self, host: str, port: int, user: str, passwd: str):
        # Prefer mysqlclient (MySQLdb). Fall back to PyMySQL.
        try:
            import MySQLdb  # type: ignore
            self._connection = MySQLdb.connect(host=host, port=port, user=user, passwd=passwd)
        except Exception:
            try:
                import pymysql  # type: ignore

                self._connection = pymysql.connect(host=host, port=port, user=user, password=passwd)
            except Exception as e:
                raise RuntimeError(
                    "Unable to import a MySQL driver. Install mysqlclient (MySQLdb) or pymysql."
                ) from e

        self._cursor = self._connection.cursor()

    def close(self) -> None:
        try:
            self._cursor.close()
        finally:
            self._connection.close()

    def select(self, query: str) -> Sequence[Tuple]:
        self._cursor.execute(query)
        return self._cursor.fetchall()

    def get_column_position(self, name: str) -> int:
        columns = [desc[0] for desc in self._cursor.description]
        for position, col in enumerate(columns):
            if col.lower() == name.lower():
                return position
        raise KeyError(name)

    def yield_tables(self, attributes: Sequence[str]) -> Iterable[Table]:
        for schema_row in self.select("Show schemas"):
            schema = schema_row[0]
            # Filter tables with Engine is not null, consistent with legacy.
            for table_row in self.select(f"Show table status in `{schema}` where Engine is not null"):
                attribute_values: Dict[str, Value] = {}
                for attribute in attributes:
                    pos = self.get_column_position(attribute)
                    if table_row[pos] is not None:
                        attribute_values[attribute] = Value(table_row[pos])
                yield Table(schema=schema, name=table_row[0], attribute_values=attribute_values)


class Output:
    def __init__(self, attribute: str, warning_limit: Optional[Value] = None, critical_limit: Optional[Value] = None):
        self._attribute = attribute
        self._warning_limit = warning_limit
        self._critical_limit = critical_limit

    def get_performance_data(self, name: str, value: int) -> str:
        msg = f"{name}.{self._attribute}={value};"
        msg += str(int(self._warning_limit)) if self._warning_limit else ""
        msg += ";"
        msg += str(int(self._critical_limit)) if self._critical_limit else ""
        return msg + ";0;"


class OutputAll(Output):
    def __init__(self, *args):
        super().__init__(*args)
        self._message = ""

    def _add(self, table: Table) -> None:
        if self._message:
            self._message += " "
        self._message += self.get_performance_data(str(table), int(table.get_attribute(self._attribute)))

    def check(self, table: Table) -> None:
        if table.get_attribute(self._attribute):
            self._add(table)

    def get_message(self, name: str) -> Optional[str]:
        if name == "performance":
            return self._message
        return None


class OutputTables(OutputAll):
    def __init__(self, table_names: Sequence[str], *args):
        super().__init__(*args)
        self._table_names = set(table_names)

    def check(self, table: Table) -> None:
        if table.get_attribute(self._attribute) and str(table) in self._table_names:
            self._add(table)


class OutputUpperLimit(Output):
    def __init__(self, *args):
        super().__init__(*args)
        self._messages: Dict[str, str] = {}

    def _add(self, name: str, table: Table, limit: Value) -> None:
        if name not in self._messages:
            self._messages[name] = ""
        elif self._messages[name]:
            self._messages[name] += " "
        self._messages[name] += f"{table}.{self._attribute} = {table.get_attribute(self._attribute)} reached {limit};"

    def check(self, table: Table) -> None:
        v = table.get_attribute(self._attribute)
        if not v:
            return
        if self._critical_limit and v > self._critical_limit:
            self._add("critical", table, self._critical_limit)
        elif self._warning_limit and v > self._warning_limit:
            self._add("warning", table, self._warning_limit)

    def get_message(self, name: str) -> Optional[str]:
        return self._messages.get(name)


class OutputAverage(Output):
    def __init__(self, *args):
        super().__init__(*args)
        self._count = 0
        self._total = 0

    def check(self, table: Table) -> None:
        v = table.get_attribute(self._attribute)
        if v:
            self._count += 1
            self._total += int(v)

    def _value(self) -> Value:
        return Value(round(self._total / self._count))

    def get_message(self, name: str) -> Optional[str]:
        if not self._count:
            return None
        if name == "ok":
            return f"average {self._attribute} = {self._value()};"
        if name == "performance":
            return self.get_performance_data("average", int(self._value()))
        return None


class OutputMaximum(Output):
    def __init__(self, *args):
        super().__init__(*args)
        self._table: Optional[Table] = None

    def check(self, table: Table) -> None:
        v = table.get_attribute(self._attribute)
        if not v:
            return
        if self._table is None or v > self._table.get_attribute(self._attribute):
            self._table = table

    def get_message(self, name: str) -> Optional[str]:
        if not self._table:
            return None
        v = self._table.get_attribute(self._attribute)
        if name == "ok":
            return f"maximum {self._attribute} = {v} for table {self._table};"
        if name == "performance":
            return self.get_performance_data("maximum", int(v))
        return None


class OutputMinimum(Output):
    def __init__(self, *args):
        super().__init__(*args)
        self._table: Optional[Table] = None

    def check(self, table: Table) -> None:
        v = table.get_attribute(self._attribute)
        if not v:
            return
        if self._table is None or v < self._table.get_attribute(self._attribute):
            self._table = table

    def get_message(self, name: str) -> Optional[str]:
        if not self._table:
            return None
        v = self._table.get_attribute(self._attribute)
        if name == "ok":
            return f"minimum {self._attribute} = {v} for table {self._table};"
        if name == "performance":
            return self.get_performance_data("minimum", int(v))
        return None


class Readme:
    """Loads README.md colocated with this plugin to provide argparse epilog."""

    def __init__(self) -> None:
        here = os.path.dirname(os.path.abspath(__file__))
        readme_path = os.path.join(here, "README.md")
        with open(readme_path, "r", encoding="utf-8") as f:
            lines = f.readlines()

        self._sections: List[str] = []
        for line in lines:
            if line.startswith("##"):
                self._sections.append(line[3:].rstrip() + ":\n")
            elif self._sections and line.strip() not in ("```", ""):
                self._sections[-1] += line

    def concatenated(self) -> str:
        return "\n".join(self._sections) + ("\n" if self._sections else "")


class Checker:
    default_modes = "rows,data_length,index_length"

    @staticmethod
    def parse_arguments():
        try:
            epilog = Readme().concatenated()
        except Exception:
            epilog = None

        def options(value: str) -> List[str]:
            return value.split(",")

        from argparse import ArgumentParser, RawTextHelpFormatter, ArgumentDefaultsHelpFormatter

        class Formatter(RawTextHelpFormatter, ArgumentDefaultsHelpFormatter):
            pass

        ap = ArgumentParser(formatter_class=Formatter, description=Checker.__doc__, epilog=epilog)
        ap.add_argument("-H", "--host", dest="host", help="hostname", default="localhost")
        ap.add_argument("-P", "--port", type=int, dest="port", default=3306)
        ap.add_argument("-u", "--user", dest="user", required=True, help="username")
        ap.add_argument("-p", "--pass", dest="passwd", required=True, help="password")
        ap.add_argument("-m", "--mode", type=options, dest="modes", default=Checker.default_modes)
        ap.add_argument("-w", "--warning", type=options, dest="warnings", help="warning limits")
        ap.add_argument("-c", "--critical", type=options, dest="criticals", help="critical limits")
        ap.add_argument("-t", "--tables", type=options, dest="tables", help="show selected tables")
        ap.add_argument("-a", "--all", dest="all", action="store_true", help="show all tables")
        ap.add_argument("-A", "--average", dest="average", action="store_true", help="show averages")
        ap.add_argument("-M", "--maximum", dest="maximum", action="store_true", help="show maximums")
        ap.add_argument("-N", "--minimum", dest="minimum", action="store_true", help="show minimums")
        return ap.parse_args()

    def __init__(self) -> None:
        args = self.parse_arguments()
        self._attributes: List[str] = []
        self._outputs: List[object] = []
        self._db = Database(args.host, args.port, args.user, args.passwd)

        for i, mode in enumerate(args.modes):
            self._attributes.append(mode)

            warning_limit = Value(args.warnings[i]) if args.warnings and i < len(args.warnings) else None
            critical_limit = Value(args.criticals[i]) if args.criticals and i < len(args.criticals) else None

            self._outputs.append(OutputUpperLimit(mode, warning_limit, critical_limit))

            if args.all:
                self._outputs.append(OutputAll(mode, warning_limit, critical_limit))
            elif args.tables:
                self._outputs.append(OutputTables(args.tables, mode, warning_limit, critical_limit))

            if args.average:
                self._outputs.append(OutputAverage(mode, warning_limit, critical_limit))
            if args.maximum:
                self._outputs.append(OutputMaximum(mode, warning_limit, critical_limit))
            if args.minimum:
                self._outputs.append(OutputMinimum(mode, warning_limit, critical_limit))

    @staticmethod
    def _concat(messages: Sequence[Optional[str]]) -> str:
        return " ".join([m for m in messages if m])

    def get_messages(self) -> Dict[str, str]:
        try:
            for table in self._db.yield_tables(self._attributes):
                for out in self._outputs:
                    out.check(table)

            names = ("ok", "warning", "critical", "performance")
            msgs: Dict[str, str] = {}
            for name in names:
                msgs[name] = self._concat([o.get_message(name) for o in self._outputs])
            return msgs
        finally:
            self._db.close()


def main() -> int:
    print("CheckMySQLTableStatus", end=" ")
    try:
        checker = Checker()
        messages = checker.get_messages()
    except Exception as e:
        print("unknown:", str(e), end=" ")
        return 3

    if messages.get("critical"):
        print("critical:", messages["critical"], end=" ")
    if messages.get("warning"):
        print("warning:", messages["warning"], end=" ")

    if not messages.get("critical") and not messages.get("warning"):
        if messages.get("ok"):
            print("ok:", messages["ok"], end=" ")
        else:
            print("ok", end=" ")

    if messages.get("performance"):
        print("|", messages["performance"], end=" ")

    if messages.get("critical"):
        return 2
    if messages.get("warning"):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
