// main.dart
import 'dart:io';
import 'dart:math';

enum Cell { empty, ship, hit, miss }

class Ship {
  final String name;
  final int size;
  List<List<int>> coords = [];
  Ship(this.name, this.size);
  bool isSunk(Set<String> hits) {
    return coords.every((c) => hits.contains('${c[0]}_${c[1]}'));
  }
}

class Board {
  final int size;
  List<List<Cell>> grid;
  List<Ship> ships = [];
  Set<String> hits = {};
  Set<String> misses = {};

  Board({this.size = 10})
      : grid = List.generate(10, (_) => List.generate(10, (_) => Cell.empty));

  bool placeShip(Ship ship, int r, int c, bool horizontal) {
    // check bounds
    if (horizontal) {
      if (c + ship.size > size) return false;
      for (int j = c; j < c + ship.size; j++) {
        if (grid[r][j] != Cell.empty) return false;
      }
      for (int j = c; j < c + ship.size; j++) {
        grid[r][j] = Cell.ship;
        ship.coords.add([r, j]);
      }
    } else {
      if (r + ship.size > size) return false;
      for (int i = r; i < r + ship.size; i++) {
        if (grid[i][c] != Cell.empty) return false;
      }
      for (int i = r; i < r + ship.size; i++) {
        grid[i][c] = Cell.ship;
        ship.coords.add([i, c]);
      }
    }
    ships.add(ship);
    return true;
  }

  bool receiveShot(int r, int c) {
    if (grid[r][c] == Cell.hit || grid[r][c] == Cell.miss) {
      // already shot
      return false;
    }
    if (grid[r][c] == Cell.ship) {
      grid[r][c] = Cell.hit;
      hits.add('${r}_${c}');
    } else {
      grid[r][c] = Cell.miss;
      misses.add('${r}_${c}');
    }
    return true;
  }

  bool allSunk() {
    return ships.every((s) => s.isSunk(hits));
  }

  String cellDisplayForOwner(int r, int c) {
    var cell = grid[r][c];
    switch (cell) {
      case Cell.empty:
        return '.';
      case Cell.ship:
        return 'S';
      case Cell.hit:
        return 'X';
      case Cell.miss:
        return 'o';
    }
  }

  String cellDisplayForOpponent(int r, int c) {
    var cell = grid[r][c];
    switch (cell) {
      case Cell.empty:
      case Cell.ship:
        return '.';
      case Cell.hit:
        return 'X';
      case Cell.miss:
        return 'o';
    }
  }
}

class Game {
  final Board player = Board();
  final Board computer = Board();
  final Random rng = Random();
  final List<Ship> fleetTemplate = [
    Ship('Carrier', 5),
    Ship('Battleship', 4),
    Ship('Cruiser', 3),
    Ship('Submarine', 3),
    Ship('Destroyer', 2),
  ];

  void start() {
    print('=== Морской бой (консольная версия) ===');
    print('Поле 10x10. Координаты: буква A-J (строка) + число 1-10 (столбец). Пример: A5');
    _placePlayerShips();
    _placeComputerShipsRandom();
    _gameLoop();
  }

  void _placePlayerShips() {
    print('\nРасстановка кораблей для игрока.');
    while (true) {
      stdout.write('Хотите расставить корабли вручную? (y/n): ');
      String? ans = stdin.readLineSync()?.trim().toLowerCase();
      if (ans == 'y') {
        for (var tpl in fleetTemplate) {
          while (true) {
            _printBoard(player, showOwn: true, showEnemy: false);
            print('Размещаем: ${tpl.name} (длина ${tpl.size})');
            stdout.write('Введите координату начала (например A1): ');
            String? coord = stdin.readLineSync()?.trim().toUpperCase();
            if (!_validateCoordFormat(coord)) {
              print('Неверный формат. Попробуйте еще.');
              continue;
            }
            var rc = _parseCoord(coord!);
            stdout.write('Горизонтально? (h) или верти́кально? (v): ');
            String? hv = stdin.readLineSync()?.trim().toLowerCase();
            if (hv != 'h' && hv != 'v') {
              print('Неверный ввод ориентации.');
              continue;
            }
            var ship = Ship(tpl.name, tpl.size);
            bool ok = player.placeShip(ship, rc[0], rc[1], hv == 'h');
            if (!ok) {
              print('Невозможно разместить корабль в этой позиции (вне поля или пересечение). Попробуйте снова.');
            } else {
              break;
            }
          }
        }
        break;
      } else if (ans == 'n') {
        _placeBoardRandom(player);
        print('Корабли игрока расставлены случайно.');
        break;
      } else {
        print('Введите y или n.');
      }
    }
  }

  void _placeComputerShipsRandom() {
    _placeBoardRandom(computer);
    print('Корабли компьютера расставлены.');
  }

  void _placeBoardRandom(Board b) {
    b.ships.clear();
    b.grid = List.generate(b.size, (_) => List.generate(b.size, (_) => Cell.empty));
    for (var tpl in fleetTemplate) {
      bool placed = false;
      while (!placed) {
        int r = rng.nextInt(b.size);
        int c = rng.nextInt(b.size);
        bool h = rng.nextBool();
        var ship = Ship(tpl.name, tpl.size);
        if (b.placeShip(ship, r, c, h)) {
          placed = true;
        }
      }
    }
  }

  void _gameLoop() {
    bool playerTurn = true;
    while (true) {
      if (playerTurn) {
        _printBothBoards();
        print('\nВаш ход. Введите координату (пример: A5). Для выхода введите "exit".');
        stdout.write('Координата: ');
        String? input = stdin.readLineSync();
        if (input == null) continue;
        input = input.trim().toUpperCase();
        if (input == 'EXIT') {
          print('Выход. Игра завершена.');
          return;
        }
        if (!_validateCoordFormat(input)) {
          print('Неверный формат координаты. Попробуйте A1..J10.');
          continue;
        }
        var rc = _parseCoord(input);
        int r = rc[0], c = rc[1];
        // check if already shot at computer
        var cell = computer.grid[r][c];
        if (cell == Cell.hit || cell == Cell.miss) {
          print('Вы уже стреляли в эту клетку. Попробуйте другую.');
          continue;
        }
        computer.receiveShot(r, c);
        if (computer.grid[r][c] == Cell.hit) {
          print('Попадание! (${input})');
          _announceIfSunk(computer, r, c, isPlayer: true);
          if (computer.allSunk()) {
            print('\nПоздравляю — вы потопили все корабли компьютера! Победа!');
            _printBothBoards(showFinal: true);
            break;
          }
          // player shoots again on hit
          continue;
        } else {
          print('Мимо.');
          playerTurn = false;
        }
      } else {
        // computer's turn (simple AI: random shots)
        print('\nХод компьютера...');
        int r, c;
        // try to be smarter: if there are last hit cells not leading to sink, target neighbors
        var target = _findTargetForComputer();
        if (target != null) {
          r = target[0];
          c = target[1];
        } else {
          do {
            r = rng.nextInt(player.size);
            c = rng.nextInt(player.size);
          } while (player.grid[r][c] == Cell.hit || player.grid[r][c] == Cell.miss);
        }
        player.receiveShot(r, c);
        String coordStr = '${String.fromCharCode(65 + r)}${c + 1}';
        if (player.grid[r][c] == Cell.hit) {
          print('Компьютер попал в $coordStr!');
          _announceIfSunk(player, r, c, isPlayer: false);
          if (player.allSunk()) {
            print('\nВсе ваши корабли потоплены — проигрыш. Компьютер победил.');
            _printBothBoards(showFinal: true);
            break;
          }
          // computer shoots again on hit
          continue;
        } else {
          print('Компьютер промахнулся в $coordStr.');
          playerTurn = true;
        }
      }
    }
  }

  // Simple targeting: find a hit cell on player's board that is not part of sunk ship and has adjacent unknown cells.
  List<int>? _findTargetForComputer() {
    for (var ship in player.ships) {
      // if ship is already sunk, skip
      if (ship.isSunk(player.hits)) continue;
    }
    for (int i = 0; i < player.size; i++) {
      for (int j = 0; j < player.size; j++) {
        if (player.grid[i][j] == Cell.hit) {
          // check neighbors for not-shot cells
          var neighbors = [
            [i - 1, j],
            [i + 1, j],
            [i, j - 1],
            [i, j + 1]
          ];
          for (var n in neighbors) {
            int nr = n[0], nc = n[1];
            if (nr >= 0 &&
                nr < player.size &&
                nc >= 0 &&
                nc < player.size &&
                player.grid[nr][nc] != Cell.hit &&
                player.grid[nr][nc] != Cell.miss) {
              return [nr, nc];
            }
          }
        }
      }
    }
    return null;
  }

  void _announceIfSunk(Board b, int r, int c, {required bool isPlayer}) {
    for (var ship in b.ships) {
      bool part = ship.coords.any((co) => co[0] == r && co[1] == c);
      if (part) {
        if (ship.isSunk(b.hits)) {
          if (isPlayer) {
            print('Вы потопили корабль компьютера: ${ship.name} (длина ${ship.size})!');
          } else {
            print('Компьютер потопил ваш корабль: ${ship.name} (длина ${ship.size}).');
          }
        }
        return;
      }
    }
  }
void _printBoard(Board b, {required bool showOwn, bool showEnemy = true}) {
  stdout.write('   ');
  for (int c = 1; c <= b.size; c++) {
    stdout.write('${c.toString().padLeft(3)}');
  }
  print('');
  for (int r = 0; r < b.size; r++) {
    stdout.write(' ${String.fromCharCode(65 + r)} ');
    for (int c = 0; c < b.size; c++) {
      String ch = showOwn ? b.cellDisplayForOwner(r, c) : b.cellDisplayForOpponent(r, c);
      stdout.write(' ${ch} ');
    }
    print('');
  }
}
void _printBothBoards({bool showFinal = false}) {
  var left = player;
  var right = computer;
  int n = player.size;

  // header
  stdout.write('   '); // было '    ', теперь на 1 меньше
  for (int c = 1; c <= n; c++) {
    stdout.write('${c.toString().padLeft(3)}');
  }
  stdout.write('     '); // промежуток между досками
  for (int c = 1; c <= n; c++) {
    stdout.write('${c.toString().padLeft(3)}');
  }
  stdout.writeln('');

  // Titles
  stdout.writeln('  Ваша доска'.padRight(n * 3 + 7) + 'Доска противника');

  // rows
  for (int r = 0; r < n; r++) {
    stdout.write(' ${String.fromCharCode(65 + r)} ');
    for (int c = 0; c < n; c++) {
      stdout.write(' ${left.cellDisplayForOwner(r, c)} ');
    }

    stdout.write('   '); // разделитель между полями

    stdout.write(' ${String.fromCharCode(65 + r)} ');
    for (int c = 0; c < n; c++) {
      String ch = showFinal
          ? right.cellDisplayForOwner(r, c)
          : right.cellDisplayForOpponent(r, c);
      stdout.write(' ${ch} ');
    }
    stdout.writeln('');
  }

  print('');
  _printShipStatus(player, 'Ваши корабли');
  _printShipStatus(computer, 'Корабли компьютера (видно только ваши попадания)');
}



  void _printShipStatus(Board b, String title) {
    print('--- $title ---');
    for (var ship in b.ships) {
      bool sunk = ship.isSunk(b.hits);
      int hitCount = ship.coords.where((c) => b.hits.contains('${c[0]}_${c[1]}')).length;
      print('${ship.name} (${ship.size}) — ${hitCount}/${ship.size} ${sunk ? "(ПОТОПЛЕН)" : ""}');
    }
    print('--------------------');
  }

  bool _validateCoordFormat(String? s) {
    if (s == null || s.isEmpty) return false;
    s = s.trim().toUpperCase();
    // allow formats: A1..J10 or 1A..10J (we'll accept letter+number)
    RegExp r = RegExp(r'^[A-J](10|[1-9])$');
    return r.hasMatch(s);
  }

  List<int> _parseCoord(String s) {
    s = s.trim().toUpperCase();
    int row = s.codeUnitAt(0) - 'A'.codeUnitAt(0);
    int col;
    var num = s.substring(1);
    col = int.parse(num) - 1;
    return [row, col];
  }
}

void main() {
  Game g = Game();
  g.start();
}
