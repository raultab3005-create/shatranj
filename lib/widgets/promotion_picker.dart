import 'package:flutter/material.dart';
import 'package:chess_vectors_flutter/chess_vectors_flutter.dart';
import '../theme.dart';

/// Shows the four promotion choices and returns 'q', 'r', 'b' or 'n'.
/// Defaults to queen if dismissed.
Future<String> showPromotionPicker(BuildContext context, bool isWhite) async {
  Widget tile(String code, String label, Widget piece) {
    final isQueen = code == 'q';
    return GestureDetector(
      onTap: () => Navigator.pop(context, code),
      child: Container(
        decoration: BoxDecoration(
          color: isQueen ? AppColors.green.withOpacity(0.18) : AppColors.surface2,
          border: Border.all(
              color: isQueen ? AppColors.green : Colors.white10,
              width: isQueen ? 2 : 1),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 44,
              width: 44,
              child: Center(
                // Vector pieces are dark; sit them on a light chip so both
                // colours stay visible on the dark sheet.
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isWhite ? Colors.white24 : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: piece,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(label,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text)),
          ],
        ),
      ),
    );
  }

  final result = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: const Text('Promote your pawn',
          style: TextStyle(fontSize: 17), textAlign: TextAlign.center),
      content: SizedBox(
        width: 300,
        child: GridView.count(
          shrinkWrap: true,
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
          children: [
            tile('q', 'Queen',
                isWhite ? WhiteQueen(size: 40) : BlackQueen(size: 40)),
            tile('r', 'Rook',
                isWhite ? WhiteRook(size: 40) : BlackRook(size: 40)),
            tile('b', 'Bishop',
                isWhite ? WhiteBishop(size: 40) : BlackBishop(size: 40)),
            tile('n', 'Knight',
                isWhite ? WhiteKnight(size: 40) : BlackKnight(size: 40)),
          ],
        ),
      ),
    ),
  );
  return result ?? 'q';
}
