Feature: Invitation responses

  Scenario: An invitee accepts
    Given Sam invited Alex to "Picnic"
    When Alex accepts
    Then Sam sees Alex as attending
