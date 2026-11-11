# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "You can't lose the game and your opponents can't win the game." (Herald of Eternal Dawn, Platinum Angel) -> a
      # static ability answering `prevents_losing?(player)`, which `Player#lose!` and the state-based actions check.
      class CantLoseGame < Data.define
        include Rule

        LINE = /\AYou can't lose the game and your opponents can't win the game\.?\z/

        def self.parse(line)
          new if LINE.match?(line)
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "CantLose"

        def class_source(name)
          "class #{name} < StaticAbility\n  def prevents_losing?(player) = player == controller\nend\n"
        end
      end
    end
  end
end
