library sea_battle;

import 'dart:io';
import 'dart:math';

enum CellState { empty, ship, hit, miss }

class Ship {
  final String name;
  final int size;
  List<Point<int>> coords = [];
  Set<Point<int>> hits = {};

  Ship(this.name, this.size);

  bool isSunk() => hits.length >= size;
}

class Board {
  final int rows;
  final int cols;
  late List<List<CellState>> grid;
  final List<Ship> ships = [];

  Board(this.rows, this.cols) {
    grid = List.generate(rows, (_) => List.filled(cols, CellState.empty));
  }

  bool inBounds(Point<int> p) => p.x >= 0 && p.x < rows && p.y >= 0 && p.y < cols;

  bool placeShip(Ship ship, Point<int> start, bool horizontal) {
    final coords = <Point<int>>[];
    for (var i = 0; i < ship.size; i++) {
      final p = Point(start.x + (horizontal ? 0 : i), start.y + (horizontal ? i : 0));
      if (!inBounds(p)) return false;
      if (grid[p.x][p.y] != CellState.empty) return false;
      coords.add(p);
    }
    for (var p in coords) {
      grid[p.x][p.y] = CellState.ship;
    }
    ship.coords = coords;
    ships.add(ship);
    return true;
  }

  Ship? shipAt(Point<int> p) {
    for (var s in ships) {
      if (s.coords.contains(p)) return s;
    }
    return null;
  }

  bool receiveShot(Point<int> p) {
    if (!inBounds(p)) return false;
    final state = grid[p.x][p.y];
    if (state == CellState.hit || state == CellState.miss) return false;
    if (state == CellState.ship) {
      grid[p.x][p.y] = CellState.hit;
      final s = shipAt(p);
      if (s != null) s.hits.add(p);
      return true;
    } else {
      grid[p.x][p.y] = CellState.miss;
      return true;
    }
  }

  bool allSunk() => ships.every((s) => s.isSunk());

  void printBoard({required bool showShips}) {
    stdout.write('  ');
    for (var c = 0; c < cols; c++) {
      stdout.write(' ${String.fromCharCode(65 + c)}');
    }
    stdout.writeln();
    for (var r = 0; r < rows; r++) {
      stdout.write((r + 1).toString().padLeft(2, ' '));
      for (var c = 0; c < cols; c++) {
        final cell = grid[r][c];
        String ch;
        switch (cell) {
          case CellState.empty:
            ch = showShips ? '.' : '.';
            break;
          case CellState.ship:
            ch = showShips ? 'S' : '.';
            break;
          case CellState.hit:
            ch = 'X';
            break;
          case CellState.miss:
            ch = 'o';
            break;
        }
        stdout.write(' $ch');
      }
      stdout.writeln();
    }
  }
}

abstract class Player {
  final String name;
  final Board board;

  Player(this.name, this.board);

  Future<void> placeShips(List<Ship> ships);

  Future<Point<int>> askShot();
}

class HumanPlayer extends Player {
  HumanPlayer(String name, Board board) : super(name, board);

  @override
  Future<void> placeShips(List<Ship> ships) async {
    stdout.writeln('\n$name, place your ships.');
    for (var ship in ships) {
      while (true) {
        stdout.writeln('\nPlacing ${ship.name} (size ${ship.size}).');
        board.printBoard(showShips: true);
        stdout.write('Enter start (e.g. A5) or `R` for random placement: ');
        final line = stdin.readLineSync();
        if (line == null) continue;
        if (line.trim().toUpperCase() == 'R') {
          final placed = _randomPlace(ship);
          if (placed) break;
          continue;
        }
        final parts = line.trim().toUpperCase().split(RegExp(r'\s+'));
        if (parts.isEmpty) continue;
        final pos = parts[0];
        final horizontal = parts.length > 1 ? parts[1].startsWith('H') : true;
        final p = _parseCoord(pos, board.rows, board.cols);
        if (p == null) {
          stdout.writeln('Invalid coordinate.');
          continue;
        }
        if (board.placeShip(ship, p, horizontal)) break;
        stdout.writeln('Cannot place ship there.');
      }
    }
  }

  bool _randomPlace(Ship ship) {
    final rand = Random();
    for (var tries = 0; tries < 200; tries++) {
      final horizontal = rand.nextBool();
      final r = rand.nextInt(board.rows);
      final c = rand.nextInt(board.cols);
      if (board.placeShip(Ship(ship.name, ship.size), Point(r, c), horizontal)) return true;
    }
    return false;
  }

  Point<int>? _parseCoord(String s, int rows, int cols) {
    if (s.length < 2) return null;
    final letter = s[0];
    final col = letter.codeUnitAt(0) - 65;
    final rowStr = s.substring(1);
    final row = int.tryParse(rowStr);
    if (row == null) return null;
    final r = row - 1;
    final c = col;
    final p = Point(r, c);
    if (p.x < 0 || p.x >= rows || p.y < 0 || p.y >= cols) return null;
    return p;
  }

  @override
  Future<Point<int>> askShot() async {
    while (true) {
      stdout.write('$name, enter shot (e.g. B4): ');
      final line = stdin.readLineSync();
      if (line == null) continue;
      final p = _parseCoord(line.trim().toUpperCase(), board.rows, board.cols);
      if (p != null) return p;
      stdout.writeln('Invalid coordinate.');
    }
  }
}

class BotPlayer extends Player {
  final Random _rand = Random();

  BotPlayer(String name, Board board) : super(name, board);

  @override
  Future<void> placeShips(List<Ship> ships) async {
    for (var ship in ships) {
      var placed = false;
      for (var tries = 0; tries < 500 && !placed; tries++) {
        final horizontal = _rand.nextBool();
        final r = _rand.nextInt(board.rows);
        final c = _rand.nextInt(board.cols);
        placed = board.placeShip(Ship(ship.name, ship.size), Point(r, c), horizontal);
      }
      if (!placed) throw StateError('Bot failed to place ships');
    }
  }

  @override
  Future<Point<int>> askShot() async {
    while (true) {
      final r = _rand.nextInt(board.rows);
      final c = _rand.nextInt(board.cols);
      final p = Point(r, c);
      final cell = board.grid[r][c];
      if (cell == CellState.hit || cell == CellState.miss) continue;
      return p;
    }
  }
}

class Game {
  final Board boardA;
  final Board boardB;
  final Player playerA;
  final Player playerB;

  Game(this.playerA, this.playerB, this.boardA, this.boardB);

  static void clearScreen() {
    // ANSI clear screen
    stdout.write('\x1B[2J\x1B[H');
  }

  Future<void> run() async {
    // Place ships
    final ships = _defaultShipsForSize(boardA.rows, boardA.cols);
    await playerA.placeShips(ships.map((s)=>Ship(s.name,s.size)).toList());
    _switchPrompt(playerA.name, playerB.name);
    await playerB.placeShips(ships.map((s)=>Ship(s.name,s.size)).toList());
    _switchPrompt(playerB.name, playerA.name);

    var current = playerA;
    var opponent = playerB;
    var currentBoard = boardA;
    var opponentBoard = boardB;

    while (true) {
      clearScreen();
      stdout.writeln('It\'s ${current.name}\'s turn');
      stdout.writeln('\nYour board:');
      currentBoard.printBoard(showShips: true);
      stdout.writeln('\nOpponent board:');
      opponentBoard.printBoard(showShips: false);

      final p = await current.askShot();
      final r = p.x, c = p.y;
      final cell = opponentBoard.grid[r][c];
      if (cell == CellState.hit || cell == CellState.miss) {
        stdout.writeln('Already shot there. Turn wasted.');
      } else if (cell == CellState.ship) {
        opponentBoard.receiveShot(p);
        final s = opponentBoard.shipAt(p);
        stdout.writeln('Hit!');
        if (s != null && s.isSunk()) stdout.writeln('You sank ${opponent.name}\'s ${s.name}!');
      } else {
        opponentBoard.receiveShot(p);
        stdout.writeln('Miss.');
      }

      if (opponentBoard.allSunk()) {
        stdout.writeln('\n${current.name} wins!');
        break;
      }

      stdout.writeln('\nPress Enter to end your turn.');
      stdin.readLineSync();
      _switchPrompt(current.name, opponent.name);

      // swap
      final tmpP = current;
      current = opponent;
      opponent = tmpP;
      final tmpB = currentBoard;
      currentBoard = opponentBoard;
      opponentBoard = tmpB;
    }
  }

  void _switchPrompt(String leaving, String coming) {
    stdout.writeln('\n$leaving finished placing / turn. Press Enter to switch to $coming.');
    stdin.readLineSync();
    clearScreen();
  }

  List<Ship> _defaultShipsForSize(int rows, int cols) {
    // Provide a simple mapping: larger boards -> more / bigger ships
    final area = rows * cols;
    if (area <= 8 * 8) {
      return [Ship('Battleship', 4), Ship('Cruiser', 3), Ship('Destroyer', 2)];
    } else if (area <= 10 * 10) {
      return [Ship('Battleship', 4), Ship('Cruiser', 3), Ship('Cruiser2', 3), Ship('Destroyer', 2)];
    } else {
      return [Ship('Carrier', 5), Ship('Battleship', 4), Ship('Cruiser', 3), Ship('Destroyer', 2)];
    }
  }
}

/// Helper to create boards and players for interactive CLI
Future<void> runInteractive() async {
  stdout.writeln('Sea Battle (console)');
  stdout.writeln('Choose board size:');
  stdout.writeln('1) 8x8');
  stdout.writeln('2) 10x10');
  stdout.writeln('3) 12x12');
  stdout.write('Select (1-3): ');
  final choice = stdin.readLineSync();
  var rows = 8;
  var cols = 8;
  if (choice == '2') {
    rows = cols = 10;
  } else if (choice == '3') {
    rows = cols = 12;
  }

  stdout.write('Play vs Bot? (y/N): ');
  final vs = stdin.readLineSync();
  final isBot = vs != null && vs.toLowerCase().startsWith('y');

  stdout.write('Enter name for Player 1: ');
  final name1 = stdin.readLineSync() ?? 'Player1';
  stdout.write('Enter name for Player 2${isBot ? ' (bot)' : ''}: ');
  final name2 = stdin.readLineSync() ?? (isBot ? 'Bot' : 'Player2');

  final board1 = Board(rows, cols);
  final board2 = Board(rows, cols);
  final player1 = HumanPlayer(name1, board1);
  final player2 = isBot ? BotPlayer(name2, board2) : HumanPlayer(name2, board2);

  final game = Game(player1, player2, board1, board2);
  await game.run();
}

