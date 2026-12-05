import 'package:flutter/material.dart';

class AnimatedIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;

  const AnimatedIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 300),
  });

  @override
  State<AnimatedIndexedStack> createState() => _AnimatedIndexedStackState();
}

class _AnimatedIndexedStackState extends State<AnimatedIndexedStack>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  int _prevIndex = 0;
  int _currentIndex = 0;
  bool _slidingLeft = true;

  @override
  void initState() {
    super.initState();
    _prevIndex = widget.index;
    _currentIndex = widget.index;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(AnimatedIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      setState(() {
        _prevIndex = oldWidget.index;
        _currentIndex = widget.index;
        _slidingLeft = _currentIndex > _prevIndex;
      });
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Stack(
          children: List.generate(widget.children.length, (index) {
            final isActive = index == _currentIndex;
            final isPrev = index == _prevIndex;
            final isAnimating = _controller.isAnimating;

            if (isActive && isPrev) {
              return Visibility(
                visible: true,
                maintainState: true,
                child: widget.children[index],
              );
            }

            final visible = isActive || (isPrev && isAnimating);

            final slideAnimation = isActive
                ? Tween<Offset>(
                    begin: _slidingLeft
                        ? const Offset(1.0, 0.0)
                        : const Offset(-1.0, 0.0),
                    end: Offset.zero,
                  ).animate(_animation)
                : Tween<Offset>(
                    begin: Offset.zero,
                    end: _slidingLeft
                        ? const Offset(-1.0, 0.0)
                        : const Offset(1.0, 0.0),
                  ).animate(_animation);

            final fadeAnimation = isActive
                ? Tween<double>(begin: 0.0, end: 1.0).animate(_animation)
                : Tween<double>(begin: 1.0, end: 0.0).animate(_animation);

            return Visibility(
              visible: visible,
              maintainState: true,
              child: SlideTransition(
                position: slideAnimation,
                child: FadeTransition(
                  opacity: fadeAnimation,
                  child: widget.children[index],
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
