# __DESCRIPTION__

# Print a greeting.
hello:
    @echo "hello from __MODULE_NAME__"

# Greet someone by name.
greet name="world":
    @echo "hello, {{name}}, from __MODULE_NAME__"
