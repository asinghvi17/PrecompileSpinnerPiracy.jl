module PrecompileSpinnerPiracy

export SpinnerIO, set_spinner!, get_spinner, SPINNERS,
       with_spinner, precompile_with_spinner, preview_spinners, demo_spinner

import Pkg
using Base.ScopedValues: @with, ScopedValue

# Original spinner characters from Base.Precompilation
const ORIGINAL_SPINNER = ["◐", "◓", "◑", "◒"]

# Additional characters we might want to replace
const ORIGINAL_SUCCESS = "✓"
const ORIGINAL_FAILURE = "✗"
const ORIGINAL_PRECOMPILABLE_ERROR = "?"

# Built-in spinner presets
const SPINNERS = Dict{Symbol, Vector{String}}(
    :moon     => ["🌑", "🌒", "🌓", "🌔", "🌕", "🌖", "🌗", "🌘"],
    :clock    => ["🕐", "🕑", "🕒", "🕓", "🕔", "🕕", "🕖", "🕗", "🕘", "🕙", "🕚", "🕛"],
    :dots     => ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"],
    :braille  => ["⣾", "⣽", "⣻", "⢿", "⡿", "⣟", "⣯", "⣷"],
    :arrows   => ["←", "↖", "↑", "↗", "→", "↘", "↓", "↙"],
    :bounce   => ["⠁", "⠂", "⠄", "⠂"],
    :growing  => ["▁", "▃", "▄", "▅", "▆", "▇", "█", "▇", "▆", "▅", "▄", "▃"],
    :box      => ["▖", "▘", "▝", "▗"],
    :circle   => ["◴", "◷", "◶", "◵"],
    :star     => ["✶", "✸", "✹", "✺", "✹", "✸"],
    :hearts   => ["💗", "💖", "💝", "💘"],
    :earth    => ["🌍", "🌎", "🌏"],
    :weather  => ["🌤️", "⛅", "🌥️", "☁️", "🌧️", "⛈️", "🌩️", "🌨️"],
    :food     => ["🍕", "🍔", "🍟", "🌭", "🍿", "🧁"],
    :animals  => ["🐶", "🐱", "🐭", "🐹", "🐰", "🦊", "🐻", "🐼"],
    :fish     => ["🐟", "🐠", "🐡", "🦈"],
    :snake    => ["⠁", "⠉", "⠙", "⠸", "⢰", "⣠", "⣄", "⡆", "⠇", "⠃"],
    :dice     => ["⚀", "⚁", "⚂", "⚃", "⚄", "⚅"],
    :default  => ORIGINAL_SPINNER,  # Keep original
)

# Current active spinner (mutable state)
const CURRENT_SPINNER = Ref{Vector{String}}(SPINNERS[:moon])
const CUSTOM_SUCCESS = Ref{Union{Nothing, String}}(nothing)
const CUSTOM_FAILURE = Ref{Union{Nothing, String}}(nothing)

"""
    set_spinner!(name::Symbol)
    set_spinner!(chars::Vector{String})

Set the spinner characters to use during precompilation.

# Examples
```julia
set_spinner!(:moon)           # Use moon phases
set_spinner!(:dots)           # Use braille dots
set_spinner!(["A", "B", "C"]) # Custom characters
```
"""
function set_spinner!(name::Symbol)
    if !haskey(SPINNERS, name)
        available = join(sort(collect(keys(SPINNERS))), ", ")
        error("Unknown spinner: $name. Available: $available")
    end
    CURRENT_SPINNER[] = SPINNERS[name]
    return CURRENT_SPINNER[]
end

function set_spinner!(chars::Vector{String})
    if isempty(chars)
        error("Spinner must have at least one character")
    end
    CURRENT_SPINNER[] = chars
    return CURRENT_SPINNER[]
end

"""
    get_spinner()

Get the currently active spinner characters.
"""
get_spinner() = CURRENT_SPINNER[]

"""
    set_success_char!(char::Union{Nothing, String})

Set a custom success character (replaces ✓). Pass `nothing` to reset.
"""
set_success_char!(char::Union{Nothing, String}) = CUSTOM_SUCCESS[] = char

"""
    set_failure_char!(char::Union{Nothing, String})

Set a custom failure character (replaces ✗). Pass `nothing` to reset.
"""
set_failure_char!(char::Union{Nothing, String}) = CUSTOM_FAILURE[] = char

#=============================================================================
  SpinnerIO - The IO wrapper that intercepts and transforms output
=============================================================================#

"""
    SpinnerIO{T<:IO} <: IO

An IO wrapper that intercepts writes and replaces precompilation spinner
characters with custom ones.

The wrapper intercepts all output and performs string replacement on the
spinner characters (◐, ◓, ◑, ◒) with your custom characters.
"""
struct SpinnerIO{T<:IO} <: IO
    io::T
end

# Forward all the essential IO interface methods
Base.isopen(s::SpinnerIO) = isopen(s.io)
Base.isreadable(s::SpinnerIO) = false
Base.iswritable(s::SpinnerIO) = iswritable(s.io)
Base.close(s::SpinnerIO) = close(s.io)
Base.flush(s::SpinnerIO) = flush(s.io)

# TTY-specific methods (needed for fancyprint detection)
Base.displaysize(s::SpinnerIO) = displaysize(s.io)

# IOContext compatibility - these are crucial for the IO to work with printstyled etc.
Base.in(key_value::Pair, s::SpinnerIO) = in(key_value, s.io)
Base.haskey(s::SpinnerIO, key) = haskey(s.io, key)
Base.getindex(s::SpinnerIO, key) = getindex(s.io, key)
Base.get(s::SpinnerIO, key, default) = get(s.io, key, default)
Base.keys(s::SpinnerIO) = keys(s.io)

# Lock support (needed for thread-safe printing)
Base.lock(s::SpinnerIO) = isdefined(s.io, :lock) ? lock(s.io) : nothing
Base.unlock(s::SpinnerIO) = isdefined(s.io, :lock) ? unlock(s.io) : nothing

# Make it work as a TTY for fancyprint detection
Base.:(==)(s::SpinnerIO, other::IO) = s.io == other
Base.:(==)(other::IO, s::SpinnerIO) = other == s.io

# For Pkg's usable_io check
function Base.getproperty(s::SpinnerIO, name::Symbol)
    if name === :io
        return getfield(s, :io)
    else
        # Forward property access to underlying IO
        return getproperty(getfield(s, :io), name)
    end
end

"""
Transform spinner characters in a string to custom characters.
"""
function transform_spinner_chars(str::AbstractString)
    result = str
    spinner = CURRENT_SPINNER[]

    # Replace each original spinner char with corresponding custom char
    for (i, orig) in enumerate(ORIGINAL_SPINNER)
        # Map to custom spinner, cycling if custom has different length
        custom_idx = mod1(i, length(spinner))
        custom_char = spinner[custom_idx]
        result = replace(result, orig => custom_char)
    end

    # Optionally replace success/failure chars
    if CUSTOM_SUCCESS[] !== nothing
        result = replace(result, ORIGINAL_SUCCESS => CUSTOM_SUCCESS[])
    end
    if CUSTOM_FAILURE[] !== nothing
        result = replace(result, ORIGINAL_FAILURE => CUSTOM_FAILURE[])
    end

    return result
end

# The main write methods that do the transformation
function Base.unsafe_write(s::SpinnerIO, p::Ptr{UInt8}, n::UInt)
    if n == 0
        return UInt(0)
    end
    str = unsafe_string(p, n)
    transformed = transform_spinner_chars(str)
    GC.@preserve transformed begin
        return unsafe_write(s.io, pointer(transformed), sizeof(transformed) % UInt)
    end
end

function Base.write(s::SpinnerIO, x::UInt8)
    return write(s.io, x)  # Single bytes pass through (part of UTF-8 sequence)
end

function Base.write(s::SpinnerIO, str::Union{String, SubString{String}})
    transformed = transform_spinner_chars(str)
    return write(s.io, transformed)
end

function Base.write(s::SpinnerIO, c::Char)
    str = string(c)
    transformed = transform_spinner_chars(str)
    return write(s.io, transformed)
end

#=============================================================================
  Public API for using the custom spinner
=============================================================================#

# Check if Pkg.DEFAULT_IO is a ScopedValue or a Ref (varies by Julia/Pkg version)
const _HAS_SCOPED_DEFAULT_IO = Pkg.DEFAULT_IO isa Base.ScopedValues.ScopedValue

"""
    with_spinner(f::Function; spinner=:moon)

Execute function `f` with custom spinner characters active for all
Pkg operations (including auto-precompilation).

This temporarily overrides Pkg's default IO to intercept and transform
spinner output.

# Example
```julia
using PrecompileSpinnerPiracy

with_spinner(spinner=:earth) do
    Pkg.add("JSON")  # Auto-precompilation will use earth spinners
end

with_spinner(spinner=:dots) do
    Pkg.update()
    Pkg.precompile()
end
```
"""
function with_spinner(f::Function; spinner::Union{Symbol, Vector{String}}=:moon)
    if spinner isa Symbol
        set_spinner!(spinner)
    else
        set_spinner!(spinner)
    end

    # Create wrapped IO with force_fancyprint to enable spinner animation
    # even in non-TTY contexts (like scripts)
    wrapped = SpinnerIO(stderr)
    # Build IOContext with force_fancyprint
    # This tells Base.Precompilation to use fancy printing even if not a TTY
    wrapped_io = IOContext(
        wrapped,
        :color => get(stderr, :color, true),
        :force_fancyprint => true
    )

    if _HAS_SCOPED_DEFAULT_IO
        # Newer Pkg.jl versions use ScopedValue
        @with Pkg.DEFAULT_IO => wrapped_io begin
            f()
        end
    else
        # Older Pkg.jl versions use a Ref
        old_io = Pkg.DEFAULT_IO[]
        try
            Pkg.DEFAULT_IO[] = wrapped_io
            f()
        finally
            Pkg.DEFAULT_IO[] = old_io
        end
    end
end

"""
    precompile_with_spinner(; spinner=:moon, kwargs...)

Run `Pkg.precompile()` with custom spinner characters.

# Example
```julia
using PrecompileSpinnerPiracy
precompile_with_spinner(spinner=:moon)
precompile_with_spinner(spinner=:dots, timing=true)
```
"""
function precompile_with_spinner(; spinner::Union{Symbol, Vector{String}}=:moon, kwargs...)
    with_spinner(spinner=spinner) do
        Pkg.precompile(; kwargs...)
    end
end

"""
    add_with_spinner(pkg; spinner=:moon, kwargs...)

Run `Pkg.add()` with custom spinner during auto-precompilation.

# Example
```julia
using PrecompileSpinnerPiracy
add_with_spinner("JSON", spinner=:earth)
add_with_spinner(["HTTP", "JSON3"], spinner=:dots)
```
"""
function add_with_spinner(pkg; spinner::Union{Symbol, Vector{String}}=:moon, kwargs...)
    with_spinner(spinner=spinner) do
        Pkg.add(pkg; kwargs...)
    end
end

"""
    update_with_spinner(; spinner=:moon, kwargs...)

Run `Pkg.update()` with custom spinner during auto-precompilation.
"""
function update_with_spinner(; spinner::Union{Symbol, Vector{String}}=:moon, kwargs...)
    with_spinner(spinner=spinner) do
        Pkg.update(; kwargs...)
    end
end

#=============================================================================
  Preview / Demo functions
=============================================================================#

"""
    preview_spinners()

Show a preview of all available spinner animations.
"""
function preview_spinners()
    println("Available spinners:")
    println("=" ^ 60)
    for (name, chars) in sort(collect(SPINNERS), by=first)
        preview = join(chars[1:min(8, length(chars))], " ")
        if length(chars) > 8
            preview *= " ..."
        end
        println("  :$(rpad(name, 12)) $preview")
    end
    println("=" ^ 60)
    println("\nUsage:")
    println("  set_spinner!(:name)")
    println("  with_spinner(spinner=:name) do ... end")
    println("  precompile_with_spinner(spinner=:name)")
end

"""
    demo_spinner(; spinner=:moon, duration=3.0, package_name="SomePackage")

Run a demo animation showing your spinner in action.

# Example
```julia
demo_spinner(spinner=:earth, duration=5.0)
demo_spinner(spinner=[:dice], package_name="MyCoolPackage")
```
"""
function demo_spinner(;
    spinner::Union{Symbol, Vector{String}}=:moon,
    duration::Float64=3.0,
    package_name::String="SomePackage"
)
    chars = spinner isa Symbol ? get(SPINNERS, spinner, SPINNERS[:moon]) : spinner

    print("\e[?25l")  # Hide cursor
    try
        start = time()
        i = 1
        while time() - start < duration
            char = chars[mod1(i, length(chars))]
            print("\r  $char Precompiling $(package_name)...")
            flush(stdout)
            sleep(0.1)
            i += 1
        end
        success = CUSTOM_SUCCESS[] !== nothing ? CUSTOM_SUCCESS[] : "✓"
        print("\r  $success Precompiling $(package_name)...    \n")
    finally
        print("\e[?25h")  # Show cursor
    end
end

"""
    demo_all_spinners(; duration_each=2.0)

Demo all available spinners one after another.
"""
function demo_all_spinners(; duration_each::Float64=2.0)
    for name in sort(collect(keys(SPINNERS)))
        println("Spinner :$name")
        demo_spinner(spinner=name, duration=duration_each, package_name=string(name))
        println()
    end
end

function __init__()
    @info """PrecompileSpinnerPiracy loaded!

    Quick start:
      preview_spinners()              # See all available spinners
      demo_spinner(spinner=:moon)     # Demo an animation

    Usage:
      with_spinner(spinner=:earth) do
          Pkg.add("SomePackage")
      end
    """
end

end # module
