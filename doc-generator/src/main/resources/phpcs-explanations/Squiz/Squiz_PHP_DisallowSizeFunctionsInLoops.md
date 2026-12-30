Bans size functions, such as `count()` or `strlen()`, inside a loop condition, where they are evaluated on every iteration. Compute the size before the loop and use the variable.
