import 'dart:math';
import 'package:flutter/material.dart';

void main() {
  runApp(const BlockPuzzleApp());
}

class BlockPuzzleApp extends StatelessWidget {
  const BlockPuzzleApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Block Puzzle',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFF0B3A6F),
      ),
      home: const BlockPuzzlePage(),
    );
  }
}

class BlockPuzzlePage extends StatefulWidget {
  const BlockPuzzlePage({super.key});
  
  @override
  State<BlockPuzzlePage> createState() => _BlockPuzzlePageState();
}

class _BlockPuzzlePageState extends State<BlockPuzzlePage> {
  
  static const int gridSize = 9;
  final Random _rng = Random();

  // Modificado: agora board armazena o índice da cor (0 = vazio, 1+ = índice da cor)
  late List<List<int>> board;
  late List<List<List<int>>> pieceSet;
  late List<List<List<int>>> currentPieces;

  int score = 0;
  int crown = 0;
  int combo = 0;

  List<Point<int>> ghostCells = [];
  Set<Point<int>> fadingCells = {};
  int? draggedPieceIndex;
  Point<int>? dragOffset;
  static const double blockMargin = 2.0;

  final List<Color> pieceColors = [
    Colors.redAccent,
    Colors.blueAccent,
    Colors.greenAccent,
    Colors.orangeAccent,
    Colors.purpleAccent,
    Colors.tealAccent,
    Colors.yellowAccent,
    Colors.pinkAccent,
  ];

  // Armazena a cor de cada peça do trio atual (índice da cor na lista pieceColors)
  late List<int> currentPieceColorIndices;

  @override
  void initState() {
    super.initState();
    _resetGame();
  }

  void _resetGame() {
    setState(() {
      // 0 = vazio, 1+ = índice da cor (começando de 1)
      board = List.generate(gridSize, (_) => List.filled(gridSize, 0));
      pieceSet = _buildPieceSet();
      currentPieces = _generateFittableTrio(board);
      score = 0;
      combo = 0;
      ghostCells.clear();
      draggedPieceIndex = null;
      dragOffset = null;
      fadingCells.clear();
    });
  }

  List<List<List<int>>> _buildPieceSet() {
    return [
      [[1]], [[1, 1]], [[1, 1, 1]], [[1, 1, 1, 1]],
      [[1, 1], [1, 1]], [[1, 0], [1, 0], [1, 1]],
      [[1, 1, 1], [0, 1, 0]], [[1, 1, 0], [0, 1, 1]],
      [[0, 1, 1], [1, 1, 0]], [[1, 1], [1, 0]],
    ];
  }

  List<List<int>> _generateFittablePiece(List<List<int>> b) {
    final indices = List<int>.generate(pieceSet.length, (i) => i)..shuffle(_rng);
    for (final idx in indices) {
      final p = pieceSet[idx];
      if (_hasAnyValidPlacement(b, p)) return p;
    }
    return [[1]];
  }

  List<List<List<int>>> _generateFittableTrio(List<List<int>> b) {
    final trio = [
      _generateFittablePiece(b),
      _generateFittablePiece(b),
      _generateFittablePiece(b),
    ];
    // Sorteia um índice de cor para cada peça (começando de 1)
    currentPieceColorIndices = List.generate(trio.length, (_) => _rng.nextInt(pieceColors.length) + 1);
    return trio;
  }

  bool _hasAnyValidPlacement(List<List<int>> b, List<List<int>> p) {
    for (int r = 0; r <= gridSize - p.length; r++) {
      for (int c = 0; c <= gridSize - p[0].length; c++) {
        if (_canPlace(b, p, r, c)) return true;
      }
    }
    return false;
  }

  bool _canPlace(List<List<int>> b, List<List<int>> p, int r, int c) {
    for (int i = 0; i < p.length; i++) {
      for (int j = 0; j < p[i].length; j++) {
        if (p[i][j] == 1) {
          final rr = r + i, cc = c + j;
          if (rr < 0 || cc < 0 || rr >= gridSize || cc >= gridSize) return false;
          if (b[rr][cc] != 0) return false; // Verifica se está ocupado (qualquer valor != 0)
        }
      }
    }
    return true;
  }

  void _placePiece(int pieceIndex, int r, int c) {
    final p = currentPieces[pieceIndex];
    if (p.isEmpty) return;

    int adjustedR = r;
    int adjustedC = c;
    if (dragOffset != null) {
      adjustedR = r - dragOffset!.x;
      adjustedC = c - dragOffset!.y;
    }

    if (!_canPlace(board, p, adjustedR, adjustedC)) return;

    setState(() {
      for (int i = 0; i < p.length; i++) {
        for (int j = 0; j < p[i].length; j++) {
          if (p[i][j] == 1) {
            final boardR = adjustedR + i;
            final boardC = adjustedC + j;
            if (boardR >= 0 && boardR < gridSize && boardC >= 0 && boardC < gridSize) {
              // Armazena o índice da cor da peça (começando de 1)
              board[boardR][boardC] = currentPieceColorIndices[pieceIndex];
              score += 10;
            }
          }
        }
      }

      final cleared = _triggerFadeAndClear();
      if (cleared > 0) {
        combo++;
        score += cleared * 100 * combo;
        if (combo > 1) score += 50;
      } else {
        combo = 0;
      }

      currentPieces[pieceIndex] = [];
      ghostCells.clear();
      draggedPieceIndex = null;
      dragOffset = null;

      if (currentPieces.every((piece) => piece.isEmpty)) {
        currentPieces = _generateFittableTrio(board);
      }

      _checkGameOver();
      crown = max(crown, score);
    });
  }

  int _triggerFadeAndClear() {
    Set<Point<int>> cellsToClear = {};
    int cleared = 0;

    // Linhas completas
    for (int r = 0; r < gridSize; r++) {
      bool rowComplete = true;
      for (int c = 0; c < gridSize; c++) {
        if (board[r][c] == 0) {
          rowComplete = false;
          break;
        }
      }
      if (rowComplete) {
        cleared++;
        for (int c = 0; c < gridSize; c++) cellsToClear.add(Point(r, c));
      }
    }

    // Colunas completas
    for (int c = 0; c < gridSize; c++) {
      bool colComplete = true;
      for (int r = 0; r < gridSize; r++) {
        if (board[r][c] == 0) {
          colComplete = false;
          break;
        }
      }
      if (colComplete) {
        cleared++;
        for (int r = 0; r < gridSize; r++) cellsToClear.add(Point(r, c));
      }
    }

    if (cellsToClear.isNotEmpty) {
      setState(() => fadingCells = cellsToClear);
      Future.delayed(const Duration(milliseconds: 280), () {
        if (mounted) {
          setState(() {
            for (final cell in cellsToClear) board[cell.x][cell.y] = 0;
            fadingCells.clear();
          });
        }
      });
    }
    
    return cleared;
  }

  void _checkGameOver() {
    bool hasValidPlacement = false;
    for (final p in currentPieces) {
      if (p.isNotEmpty && _hasAnyValidPlacement(board, p)) {
        hasValidPlacement = true;
        break;
      }
    }
    
    if (!hasValidPlacement) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _showGameOver();
      });
    }
  }

  void _showGameOver() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Fim de jogo'),
        content: Text('Sua pontuação: $score\n\nMelhor pontuação: $crown'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _resetGame();
            },
            child: const Text('Jogar novamente'),
          ),
        ],
      ),
    );
  }

  void _setGhost(List<List<int>> p, int r, int c) {
    final cells = <Point<int>>[];
    final baseR = r - (dragOffset?.x ?? 0);
    final baseC = c - (dragOffset?.y ?? 0);
    
    for (int i = 0; i < p.length; i++) {
      for (int j = 0; j < p[i].length; j++) {
        if (p[i][j] == 1) {
          final rr = baseR + i;
          final cc = baseC + j;
          if (rr >= 0 && cc >= 0 && rr < gridSize && cc < gridSize) {
            cells.add(Point(rr, cc));
          }
        }
      }
    }
    
    setState(() => ghostCells = cells);
  }

  bool _isGhostCell(int r, int c) {
    return ghostCells.any((pt) => pt.x == r && pt.y == c);
  }

  // Calcula o ponto de arraste como o centro inferior da peça
  Point<int> _computeDragCenterOffset(List<List<int>> p) {
    final rows = p.length;
    final cols = p[0].length;
    
    // Encontra a última linha que tem pelo menos um bloco
    int lastRowWithBlock = -1;
    for (int i = 0; i < rows; i++) {
      for (int j = 0; j < cols; j++) {
        if (p[i][j] == 1) {
          lastRowWithBlock = i;
          break;
        }
      }
      if (lastRowWithBlock != -1) break;
    }
    
    // Se não encontrou, usa a última linha
    if (lastRowWithBlock == -1) lastRowWithBlock = rows - 1;
    
    // Encontra a coluna central
    int centerCol = cols ~/ 2;
    
    // Se a posição central não tiver bloco, procura o mais próximo
    if (p[lastRowWithBlock][centerCol] == 0) {
      // Procura o bloco mais próximo na última linha
      int closestCol = centerCol;
      int minDistance = cols + 1;
      
      for (int j = 0; j < cols; j++) {
        if (p[lastRowWithBlock][j] == 1) {
          int distance = (j - centerCol).abs();
          if (distance < minDistance) {
            minDistance = distance;
            closestCol = j;
          }
        }
      }
      
      // Se não encontrou na última linha, procura em qualquer linha
      if (minDistance > cols) {
        for (int i = 0; i < rows; i++) {
          for (int j = 0; j < cols; j++) {
            if (p[i][j] == 1) {
              int distance = (j - centerCol).abs();
              if (distance < minDistance) {
                minDistance = distance;
                closestCol = j;
                lastRowWithBlock = i;
              }
            }
          }
        }
      }
      centerCol = closestCol;
    }
    
    return Point(lastRowWithBlock, centerCol);
  }

  @override
  Widget build(BuildContext context) {
    final cellSize = MediaQuery.of(context).size.width / 13;
    
    return Scaffold(
      backgroundColor: const Color(0xFF0B3A6F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.emoji_events, color: Colors.amber),
            const SizedBox(width: 8),
            Text('$crown', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(width: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.pinkAccent, borderRadius: BorderRadius.circular(20)),
              child: Text('$score', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 24),
            IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: _resetGame),
          ],
        ),
      ),
      body: Column(
        children: [
          Flexible(
            fit: FlexFit.loose,
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A2F5A),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.max,
                    children: List.generate(gridSize, (r) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(gridSize, (c) {
                          final filled = board[r][c] != 0; // Modificado: != 0 significa preenchido
                          final isFading = fadingCells.contains(Point(r, c));
                          final colorIndex = board[r][c]; // Índice da cor (0 = vazio, 1+ = cor)
                          
                          return DragTarget<int>(
                            onWillAccept: (pieceIndex) {
                              if (pieceIndex == null || pieceIndex >= currentPieces.length) return false;
                              final p = currentPieces[pieceIndex];
                              if (p.isEmpty) return false;
                              int baseR = r, baseC = c;
                              if (dragOffset != null) {
                                baseR = r - dragOffset!.x;
                                baseC = c - dragOffset!.y;
                              }
                              bool canPlace = _canPlace(board, p, baseR, baseC);
                              if (canPlace) _setGhost(p, r, c);
                              else setState(() => ghostCells.clear());
                              return canPlace;
                            },
                            onLeave: (_) => setState(() => ghostCells.clear()),
                            onAccept: (pieceIndex) => _placePiece(pieceIndex, r, c),
                            builder: (context, candidateData, rejectedData) {
                              return AnimatedOpacity(
                                duration: const Duration(milliseconds: 260),
                                opacity: isFading ? 0.0 : 1.0,
                                child: Container(
                                  width: cellSize,
                                  height: cellSize,
                                  margin: const EdgeInsets.all(1),
                                  decoration: BoxDecoration(
                                    // Se preenchido, usa a cor do índice; se não, cor padrão
                                    color: filled 
                                        ? pieceColors[colorIndex - 1] // -1 porque o índice começa de 1
                                        : const Color(0xFF0D4178),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  // Sombra/ghost
                                  child: (!filled && _isGhostCell(r, c))
                                      ? Container(
                                          decoration: BoxDecoration(
                                            color: Colors.orangeAccent.withOpacity(0.35),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                        )
                                      : null,
                                ),
                              );
                            },
                          );
                        }),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
          
          if (combo > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('COMBO x$combo!', style: const TextStyle(color: Colors.amber, fontSize: 20, fontWeight: FontWeight.bold, shadows: [Shadow(blurRadius: 10, color: Colors.amber)])),
            ),
          
          // Área das peças com área de toque quadrada
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(3, (i) {
                final p = currentPieces[i];
                if (p.isEmpty) {
                  return Container(
                    width: cellSize * 3,
                    height: cellSize * 3,
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withOpacity(0.1), width: 2),
                    ),
                    child: const Center(child: Icon(Icons.check, color: Colors.green, size: 30)),
                  );
                }

                final previewBlockSize = cellSize * 0.6;
                
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (details) {
                    // Sempre usa o centro inferior da peça como ponto de arraste
                    dragOffset = _computeDragCenterOffset(p);
                    draggedPieceIndex = i;
                  },
                  child: Container(
                    width: cellSize * 3,
                    height: cellSize * 3,
                    alignment: Alignment.center,
                    child: Draggable<int>(
                      data: i,
                      // Usa a estratégia padrão: ancorar pelo canto superior esquerdo do widget
                      dragAnchorStrategy: childDragAnchorStrategy,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Transform.scale(
                          scale: 1.2,
                          child: _buildPiecePreview(p, cellSize * 0.8, pieceIndex: i, withBorder: false),
                        ),
                      ),
                      childWhenDragging: Opacity(
                        opacity: 0.3,
                        child: _buildPiecePreview(p, previewBlockSize, pieceIndex: i),
                      ),
                      onDragStarted: () => setState(() => draggedPieceIndex = i),
                      onDragEnd: (_) => setState(() {
                        ghostCells.clear();
                        draggedPieceIndex = null;
                      }),
                      child: Container(
                        width: cellSize * 4,
                        height: cellSize * 4,
                        alignment: Alignment.center,
                        child: _buildPiecePreview(p, previewBlockSize, pieceIndex: i),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('Arraste as peças para o tabuleiro\nComplete linhas ou colunas para limpar', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _buildPiecePreview(List<List<int>> p, double blockSize, {required int pieceIndex, bool withBorder = true}) {
    if (p.isEmpty) return Container(width: blockSize * 3, height: blockSize * 3);
    final rows = p.length;
    final cols = p[0].length;
    
    // Obtém a cor da peça baseada no índice
    final pieceColor = pieceColors[currentPieceColorIndices[pieceIndex] - 1];
    
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(rows, (i) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(cols, (j) {
              final filled = p[i][j] == 1;
              return Container(
                width: blockSize,
                height: blockSize,
                margin: const EdgeInsets.all(blockMargin),
                decoration: BoxDecoration(
                  color: filled ? pieceColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: withBorder && filled ? Border.all(
                    color: Colors.white.withOpacity(0.3),
                    width: 1.0,
                  ) : null,
                ),
              );
            }),
          );
        }),
      ),
    );
  }

  @override
  void dispose() {
    fadingCells.clear();
    ghostCells.clear();
    super.dispose();
  }
}