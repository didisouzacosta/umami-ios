/// Why an event was dropped before reaching the queue.
enum ValidationError: Error, Equatable, Sendable {
    case emptyName
    case nameTooLong
    case forbiddenFirstCharacter
    case invalidKey
    case numberOutOfRange
    case tooManyProperties
    case invalidPath
}
