extends RefCounted
## Маршруты каталога и сквозной проверки ввода. Пробел разделяет ходы.
## ID комнаты — переход, буква с номером — действие, N#XX — исход, N:имя — предмет.
const VERBS := {"a": "do", "t": "take", "p": "pry", "w": "wave", "z": "pair", "l": "look"}

# Решения из playdesk/verify.cjs с реальным морским путём и финишем гонки.
const ROUTES := [
	"ferry z2 shore vh a1 t4 zoom-01 t1 t2 vh port stores lev treasure zoom-03 p4 p5 w6 t1 treasure lev 1#07 stores port a3 song a1 a7 3#11 sea camp t2 t3 gates 1#14 siege zoom-04 t1 t2 3:Железный_палец 4:Петля_от_щита siege a2 zoom-04 t6 siege town court a1 zoom-05 t1 t2 3#17 court iout p2 secret z1 t2 iout hub iout hub road hub district hub a2 t3 varn t2 hub district river sluice 3#24 river district war a1 district traces zoom-08 t1 traces district war a2 a3 3#28 district cat a1 t3 vault zoom-09 1:Мерка t2 t3 p4 4:Отвес_без_шнура 5:Каменный_клин vault 1#31 cat road line battle a3 p4 4#21 after recogn fight return exit",
	"ferry p3 shore vh port stores lev a1 t6 stores zoom-02 3:Гирька_с_ладьёй stores lev a2 stores l1 1#08 a4 port song a7 l6 3#12 sea camp t2 gates 1#15 siege zoom-04 p3 p4 siege town court a2 zoom-05 t1 t2 3#18 court iout hub district river sluice 3#25 river district traces zoom-08 t1 traces district war a2 a3 3#29 district cat a1 t3 vault 1:Мерка 1#32 cat road line battle a1 1#22 after recogn fight return exit",
	"ferry a1 a1 1#05 vh port stores lev a5 stores 5#09 port song 2#13 sea camp t2 1#16 gates siege zoom-04 p3 p4 siege town court 4#19 iout hub district river sluice 3#26 river district war p2 2#30 traces district cat vault p2 2#33 cat road line p5 a5 race after t2 recogn fight return exit",
	"ferry p3 shore vh port sea camp t2 1#16 gates siege zoom-04 p3 p4 siege town iout hub road line battle a1 1#22 after recogn fight return exit",
]
