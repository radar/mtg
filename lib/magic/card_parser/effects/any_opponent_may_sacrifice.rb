# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "any opponent may sacrifice a creature of their choice. If a player does, tap ~ and put a +1/+1 counter on it."
      # (Desecration Demon). Each opponent with something to sacrifice is asked in turn (an `OpponentSacrificeChoice`,
      # a `Choice::May` the opponent makes: `game.resolve_choice!(sacrifice:)` / `game.skip_choice!`); the first who
      # sacrifices runs the effects, which must be plain ("it" is ~), and nobody after them is asked.
      class AnyOpponentMaySacrifice < Data.define(:type, :effects)
        include Effect

        LINE = /\AAny opponent may sacrifice an? (?<type>creature|artifact|enchantment|land|permanent) of their choice\. If a player does, (?<rest>.+)\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          list = EffectList.parse(m[:rest].gsub(/\bon it\b/, "on ~")) or return
          return unless list.effects.all? { ConditionalEffect.plain?(_1) }

          new(type: m[:type].downcase, effects: list.effects)
        end

        def definitions
          candidates = type == "permanent" ? "player.permanents" : "player.permanents.select { _1.type?(#{type.capitalize.inspect}) }"
          body = effects.map(&:resolve_call).join("\n").gsub(THIS, "actor").lines.map { "    #{_1.chomp}\n" }.join
          <<~RUBY
            class OpponentSacrificeChoice < Magic::Choice::May
              attr_reader :player

              # The opponents who may sacrifice, in turn order; the first one is asked.
              def self.ask(actor:, players:)
                players = players.select { |player| new(actor:, player:).candidates.any? }
                actor.game.choices.add(new(actor:, player: players.first, rest: players.drop(1))) if players.any?
              end

              def initialize(actor:, player:, rest: [])
                super(actor:)
                @player = player
                @rest = rest
              end

              def chooser = player

              def candidates = #{candidates}

              def resolve!(sacrifice: nil)
                sacrifice ||= candidates.first
                raise ArgumentError, "can't sacrifice \#{sacrifice&.name.inspect}" unless candidates.include?(sacrifice)

                sacrifice.sacrifice!
            #{body.chomp}
              end

              def decline!
                self.class.ask(actor:, players: @rest)
              end
            end
          RUBY
        end

        def resolve_call = "OpponentSacrificeChoice.ask(actor: #{THIS}, players: game.opponents(controller))"
      end
    end
  end
end
