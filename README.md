# PrecompileSpinnerPiracy.jl

Replace Julia's precompilation spinner with custom ASCII art via type piracy!

![moon spinner demo](https://github.com/user-attachments/assets/placeholder.gif)

## Installation

```julia
using Pkg
Pkg.add(url="https://github.com/asinghvi17/PrecompileSpinnerPiracy.jl")
```

## Usage

```julia
using PrecompileSpinnerPiracy

# See all available spinners
preview_spinners()

# Use moon phases during any Pkg operation
with_spinner(spinner=:moon) do
    Pkg.add("SomePackage")
end

# Convenience functions
precompile_with_spinner(spinner=:earth)
add_with_spinner("HTTP", spinner=:dots)

# Custom spinner characters
with_spinner(spinner=["🔴", "🟠", "🟡", "🟢"]) do
    Pkg.update()
end

# Demo the animation
demo_spinner(spinner=:animals, duration=3.0)
```

## Available Spinners

| Name | Preview |
|------|---------|
| `:moon` | 🌑 🌒 🌓 🌔 🌕 🌖 🌗 🌘 |
| `:earth` | 🌍 🌎 🌏 |
| `:clock` | 🕐 🕑 🕒 🕓 🕔 🕕 🕖 🕗 🕘 🕙 🕚 🕛 |
| `:dots` | ⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏ |
| `:braille` | ⣾ ⣽ ⣻ ⢿ ⡿ ⣟ ⣯ ⣷ |
| `:arrows` | ← ↖ ↑ ↗ → ↘ ↓ ↙ |
| `:hearts` | 💗 💖 💝 💘 |
| `:animals` | 🐶 🐱 🐭 🐹 🐰 🦊 🐻 🐼 |
| `:food` | 🍕 🍔 🍟 🌭 🍿 🧁 |
| `:fish` | 🐟 🐠 🐡 🦈 |
| `:dice` | ⚀ ⚁ ⚂ ⚃ ⚄ ⚅ |
| `:star` | ✶ ✸ ✹ ✺ |
| `:box` | ▖ ▘ ▝ ▗ |
| `:circle` | ◴ ◷ ◶ ◵ |
| `:growing` | ▁ ▃ ▄ ▅ ▆ ▇ █ |
| `:snake` | ⠁ ⠉ ⠙ ⠸ ⢰ ⣠ ⣄ ⡆ ⠇ ⠃ |
| `:weather` | 🌤️ ⛅ 🌥️ ☁️ 🌧️ ⛈️ 🌩️ 🌨️ |
| `:bounce` | ⠁ ⠂ ⠄ ⠂ |
| `:default` | ◐ ◓ ◑ ◒ (original) |

## How It Works

This package uses a clever IO wrapper technique:

1. **SpinnerIO**: A custom `IO` type that wraps `stderr` and intercepts all writes, replacing the original spinner characters (`◐`, `◓`, `◑`, `◒`) with your custom ones.

2. **Pkg.DEFAULT_IO Hook**: Uses Pkg's internal `DEFAULT_IO` mechanism to inject the wrapped IO during package operations.

3. **Force Fancy Print**: Adds `:force_fancyprint => true` to the IOContext so the animated spinner appears even in non-TTY contexts (like scripts).

## API

### Main Functions

- `with_spinner(f; spinner=:moon)` - Execute function with custom spinner
- `precompile_with_spinner(; spinner=:moon, kwargs...)` - Run Pkg.precompile with custom spinner
- `add_with_spinner(pkg; spinner=:moon, kwargs...)` - Run Pkg.add with custom spinner
- `update_with_spinner(; spinner=:moon, kwargs...)` - Run Pkg.update with custom spinner

### Configuration

- `set_spinner!(name::Symbol)` - Set spinner by name
- `set_spinner!(chars::Vector{String})` - Set custom spinner characters
- `get_spinner()` - Get current spinner characters
- `set_success_char!(char)` - Custom success character (replaces ✓)
- `set_failure_char!(char)` - Custom failure character (replaces ✗)

### Demo/Preview

- `preview_spinners()` - Show all available spinners
- `demo_spinner(; spinner=:moon, duration=3.0)` - Animate a spinner demo
- `demo_all_spinners(; duration_each=2.0)` - Demo all spinners

## License

MIT
