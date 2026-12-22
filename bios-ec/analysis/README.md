# EC code analysis scripts

Put `G614JVAS.334` in this folder. Only Python 3 is needed. The addresses are specific to BIOS 334.

```bash
python3 ec_dis.py G614JVAS.334 16aa8-16ad0
python3 refs.py 86E2
```

- `ec_dis.py`: turns an address range into 8051 instructions.
- `refs.py`: finds code that uses a memory address.
- `switch_tables.py`: decodes `switch` tables.
