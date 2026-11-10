# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::ReturnFromGraveyard do
  include CardParserHelpers
  include_context "two player game"

  it "accepts 'instant or sorcery card'" do
    text = "Test Thing {1}{W}\nCreature — Monk\nWhen ~ enters, return target instant or sorcery card from your graveyard to your hand.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include('_1.type?("Instant") || _1.type?("Sorcery")')
  end

  describe "'target card of the chosen type'" do
    let(:text) do
      "Parsed Pennant {2}\nArtifact\nAs ~ enters, choose Elemental, Elf, Faerie, Giant, Goblin, Kithkin, Merfolk, or Treefolk.\n" \
        "{2}, {T}, Sacrifice ~: Return target card of the chosen type from your graveyard to your hand.\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      load_card("Parsed Goblin {R}\nCreature — Goblin\n1/1\n")
      go_to_main_phase!
    end

    let!(:pennant) do
      ResolvePermanent("Parsed Pennant", owner: p1).tap do
        game.settle!
        game.resolve_choice!(creature_type: "Goblin")
      end
    end

    it "returns a card of the chosen type, and only one" do
      goblin = Card("Parsed Goblin", owner: p1)
      bears = Card("Grizzly Bears", owner: p1)
      p1.graveyard.add(goblin)
      p1.graveyard.add(bears)
      p1.add_mana(green: 2)
      p1.activate_ability(ability: pennant.activated_abilities.first) { |a| a.pay_mana(generic: { green: 2 }).targeting(goblin) }
      game.stack.resolve!
      game.settle!

      expect(p1.hand.cards).to include(goblin)
      expect(p1.graveyard.cards).to include(bears)
    end

    it "can't target a card of another type" do
      bears = Card("Grizzly Bears", owner: p1)
      p1.graveyard.add(bears)
      p1.add_mana(green: 2)
      expect do
        p1.activate_ability(ability: pennant.activated_abilities.first) { |a| a.pay_mana(generic: { green: 2 }).targeting(bears) }
      end.to raise_error(StandardError)
    end
  end
end
