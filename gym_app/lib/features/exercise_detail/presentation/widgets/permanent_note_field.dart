import 'package:flutter/material.dart';
import 'package:gym_app/app/theme/app_colors.dart';

class PermanentNoteField extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback onSave;
  final FocusNode focusNode;
  final bool hasUnsavedChanges;
  final int maxLength;

  const PermanentNoteField({
    super.key,
    required this.controller,
    required this.onSave,
    required this.focusNode,
    required this.hasUnsavedChanges,
    this.maxLength = 255,
  });

  @override
  State<PermanentNoteField> createState() => _PermanentNoteFieldState();
}

class _PermanentNoteFieldState extends State<PermanentNoteField> {
  bool _didAutoScrollForCurrentFocus = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (!widget.focusNode.hasFocus) {
      _didAutoScrollForCurrentFocus = false;
    }
  }

  void _scrollIntoViewOnce(BuildContext textFieldContext) {
    if (_didAutoScrollForCurrentFocus) {
      return;
    }

    _didAutoScrollForCurrentFocus = true;

    Future.delayed(const Duration(milliseconds: 300), () {
      if (!textFieldContext.mounted) {
        return;
      }

      Scrollable.ensureVisible(
        textFieldContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color buttonBackgroundColor = widget.hasUnsavedChanges
        ? AppColors.timerYellow
        : AppColors.accent;

    final String buttonText = widget.hasUnsavedChanges ? 'Save note' : 'Saved';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: widget.controller,
        builder: (context, value, _) {
          final int currentLength = value.text.length;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Permanent note',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (textFieldContext) {
                  return TextField(
                    controller: widget.controller,
                    focusNode: widget.focusNode,
                    maxLength: widget.maxLength,
                    minLines: 3,
                    maxLines: 5,
                    onTap: () {
                      _scrollIntoViewOnce(textFieldContext);
                    },
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Add a note for this exercise...',
                      hintStyle: const TextStyle(color: AppColors.textMuted),
                      counterText: '',
                      filled: true,
                      fillColor: AppColors.surfaceLight,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppColors.accent,
                          width: 1.5,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: widget.hasUnsavedChanges ? widget.onSave : null,
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: buttonBackgroundColor,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: AppColors.completed,
                    disabledForegroundColor: AppColors.textSecondary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    buttonText,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '$currentLength / ${widget.maxLength}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
