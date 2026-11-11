# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Look at the top N cards with a qualified creature card" do
  include_context "two player game"

  describe "\"{2}{W}: Look at the top four cards of your library. You may reveal a creature card with power 2 or less from among them and put it into your hand. Put the rest on the bottom of your library in a random order.\"" do
    let(:text) do
      "Parsed Rallier {3}{W}\nCreature — Human Warrior\n{2}{W}: Look at the top four cards of your library. You may reveal a creature card with power 2 or less from among them and put it into your hand. Put the rest on the bottom of your library in a random order.\n3/3\n"
    end

    before do
      unless Magic::Cards.const_defined?(:ParsedRallier)
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
    end

    let!(:rallier) { ResolvePermanent("Parsed Rallier", owner: p1) }
    let!(:bears) { Card("Grizzly Bears", owner: p1) }
    let!(:dreadmaw) { Card("Colossal Dreadmaw", owner: p1) }

    before do
      p1.library.add(dreadmaw)
      p1.library.add(bears)
      p1.add_mana(white: 3)
      p1.activate_ability(ability: rallier.activated_abilities.first) { _1.pay_mana(generic: { white: 2 }, white: 1) }
      game.stack.resolve!
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "offers only creature cards with power 2 or less" do
      expect(game.choices.last.choices).to eq([bears])
    end

    it "puts the chosen card into the hand and the rest on the bottom" do
      game.resolve_choice!(target: bears)

      expect(p1.hand.cards).to include(bears)
      expect(p1.library.cards.last(3)).to include(dreadmaw)
    end
  end

  describe "\"{4}{G}{G}, {T}: Look at the top six cards of your library. You may reveal a creature card with mana value less than or equal to the number of lands you control from among them and put it onto the battlefield. Put the rest on the bottom in a random order.\"" do
    let(:text) do
      "Parsed Exuberant Looter {G}\nLegendary Creature — Beast Noble\n{4}{G}{G}, {T}: Look at the top six cards of your library. You may reveal a creature card with mana value less than or equal to the number of lands you control from among them and put it onto the battlefield. Put the rest on the bottom in a random order.\n1/1\n"
    end

    before do
      unless Magic::Cards.const_defined?(:ParsedExuberantLooter)
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
    end

    let!(:explorer) { ResolvePermanent("Parsed Exuberant Looter", owner: p1) }
    let!(:bears) { Card("Grizzly Bears", owner: p1) }
    let!(:dreadmaw) { Card("Colossal Dreadmaw", owner: p1) }

    def activate
      p1.library.add(dreadmaw)
      p1.library.add(bears)
      p1.add_mana(green: 6)
      p1.activate_ability(ability: explorer.activated_abilities.first) { _1.pay_mana(generic: { green: 4 }, green: 2) }
      game.stack.resolve!
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
    end

    it "offers creature cards with mana value up to the number of lands, and puts the chosen one onto the battlefield" do
      2.times { ResolvePermanent("Forest", owner: p1) }
      activate

      expect(game.choices.last.choices).to eq([bears])
      game.resolve_choice!(target: bears)

      expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
      expect(p1.library.cards).not_to include(bears)
      expect(p1.library.cards.last(5)).to include(dreadmaw)
      expect(explorer).to be_tapped
    end

    it "offers the bigger creature with enough lands" do
      6.times { ResolvePermanent("Forest", owner: p1) }
      activate

      expect(game.choices.last.choices).to contain_exactly(bears, dreadmaw)
    end

    it "offers nothing with too few lands" do
      ResolvePermanent("Forest", owner: p1)
      activate

      expect(game.choices.last.choices).to be_empty
      game.skip_choice!
      expect(p1.library.cards.last(6)).to include(bears, dreadmaw)
    end
  end
end
