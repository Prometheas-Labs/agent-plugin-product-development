Feature: Decline an invitation with a note

  Scenario: The organizer sees the note
    Given Sam invited Alex to "Picnic"
    When Alex declines with the note "Away that weekend"
    Then Sam sees "Away that weekend" beside Alex's answer
