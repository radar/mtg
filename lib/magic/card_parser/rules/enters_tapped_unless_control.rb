# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "~ enters tapped unless <condition>." The condition becomes a boolean expression; the card enters tapped
      # when it is false. Supported conditions:
      #
      #   you control a Forest / an Island or a Swamp / a Mount or Vehicle
      #   you control a basic land / a legendary creature
      #   you control two or more other lands / two or fewer other lands / two or more basic lands
      #   you control three or more other Swamps
      #   you have two or more opponents
      #   a player has 13 or less life
      #   your opponents control eight or more lands
      class EntersTappedUnlessControl < Data.define(:condition)
        include Rule

        LINE = /\A~ enters(?: the battlefield)? tapped unless (?<condition>.+?)\.?\z/
        SUBTYPE = /[A-Z][a-z]+/
        COUNT = /(?<n>\w+) or (?<dir>more|fewer)/

        def self.parse(line)
          return unless (m = LINE.match(line))

          condition = condition_source(m[:condition])
          new(condition:) if condition
        end

        def self.condition_source(text)
          case text
          when /\Ayou control an? (?<first>#{SUBTYPE}) or an? (?<second>#{SUBTYPE})\z/
            "controller.permanents.by_any_type(#{$~[:first].inspect}, #{$~[:second].inspect}).any?"
          when /\Ayou control an? (?<first>#{SUBTYPE}) or (?<second>#{SUBTYPE})\z/
            "controller.permanents.by_any_type(#{$~[:first].inspect}, #{$~[:second].inspect}).any?"
          when /\Ayou control an? (?<type>Plains|Island|Swamp|Mountain|Forest)\z/
            "controller.permanents.by_any_type(#{$~[:type].inspect}).any?"
          when /\Ayou control a basic land\z/
            "controller.lands.basic_lands.any?"
          when /\Ayou control a legendary creature\z/
            "controller.creatures.any?(&:legendary?)"
          when /\Ayou control #{COUNT} (?:other )?(?<what>basic lands|lands|#{SUBTYPE}s)\z/
            count = "#{owned_source($~[:what])}.count"
            compare(count, $~[:n], $~[:dir])
          when /\Ayou have #{COUNT} opponents\z/
            compare("game.opponents(controller).count", $~[:n], $~[:dir])
          when /\Aa player has (?<life>\d+) or less life\z/
            "game.players.any? { |player| player.life <= #{$~[:life]} }"
          when /\Ayour opponents control #{COUNT} lands\z/
            compare("game.opponents(controller).sum { |player| player.lands.count }", $~[:n], $~[:dir])
          end
        end

        def self.owned_source(what)
          case what
          when "lands" then "controller.lands"
          when "basic lands" then "controller.lands.basic_lands"
          else "controller.permanents.by_any_type(#{what.delete_suffix('s').inspect})"
          end
        end

        def self.compare(count, word, direction)
          "#{count} #{direction == 'more' ? '>=' : '<='} #{Number.parse(word)}"
        end

        def body_source = "def enters_tapped? = !(#{condition})\n"
      end
    end
  end
end
