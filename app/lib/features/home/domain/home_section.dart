/// The four bottom-navigation destinations.
///
/// An enum rather than a string or an int index: a typo becomes a compile
/// error, and adding a destination in a later phase forces every `switch` to be
/// updated instead of silently falling through.
library;

enum HomeSection {
  home,
  tools,
  projects,
  library,
}
