import 'package:flutter/material.dart';
import 'package:muzik_app/widgets/custom_bottom_sheet.dart';

class PremiumNameEntrySheet extends StatefulWidget {
  const PremiumNameEntrySheet({
    super.key,
    required this.title,
    required this.nameLabel,
    required this.cancelLabel,
    required this.saveLabel,
    required this.accentColor,
    required this.icon,
  });

  final String title;
  final String nameLabel;
  final String cancelLabel;
  final String saveLabel;
  final Color accentColor;
  final IconData icon;

  static Future<String?> show({
    required BuildContext context,
    required String title,
    required String nameLabel,
    required String cancelLabel,
    required String saveLabel,
    required Color accentColor,
    required IconData icon,
  }) {
    return CustomBottomSheet.showContent<String>(
      context: context,
      isScrollControlled: true,
      child: PremiumNameEntrySheet(
        title: title,
        nameLabel: nameLabel,
        cancelLabel: cancelLabel,
        saveLabel: saveLabel,
        accentColor: accentColor,
        icon: icon,
      ),
    );
  }

  @override
  State<PremiumNameEntrySheet> createState() => _PremiumNameEntrySheetState();
}

class _PremiumNameEntrySheetState extends State<PremiumNameEntrySheet> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final foregroundColor = widget.accentColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + keyboardInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: widget.accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(widget.icon, color: widget.accentColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _nameController,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: const TextStyle(color: Colors.white),
              cursorColor: widget.accentColor,
              decoration: InputDecoration(
                hintText: widget.nameLabel,
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                ),
                prefixIcon: Icon(
                  Icons.badge_outlined,
                  color: widget.accentColor,
                ),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.045),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: widget.accentColor),
                ),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white70,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(widget.cancelLabel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _nameController.text.trim().isEmpty
                        ? null
                        : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.accentColor,
                      foregroundColor: foregroundColor,
                      disabledBackgroundColor:
                          widget.accentColor.withValues(alpha: 0.3),
                      disabledForegroundColor:
                          foregroundColor.withValues(alpha: 0.6),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(widget.saveLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
