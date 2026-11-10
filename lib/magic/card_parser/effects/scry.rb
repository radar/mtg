# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Scry 1." Scry is a player choice, so the effects after it in the same
      # spell run when that choice resolves (see Rules::SpellEffect).
      # "Target player scries X, then draws a card." (Kozilek's Command) is a targeted scry
      # whose Choice (`Choice::ScryThenDraw`) draws for the scrying player.
      class Scry < Data.define(:amount, :who, :draw)
        include Effect

        LINE = /\A(?:(?<who>target player) scries|Scry) (?<amount>\d+|\w+)(?<draw>, then draws a card)?\.?\z/i

        def initialize(amount:, who: nil, draw: false) = super

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(amount: Number.parse(m[:amount]), who: m[:who]&.downcase, draw: !m[:draw].nil?)
        end

        def target_choices = ("game.players" if who)

        def choice_base = draw ? "Magic::Choice::ScryThenDraw" : "Magic::Choice::Scry"
        def choice_class_name = "ScryChoice"
        def choice_args = ["amount: #{amount}", ("player: target" if who)].compact.join(", ")
      end
    end
  end
end
