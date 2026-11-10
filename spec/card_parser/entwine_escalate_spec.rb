# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Entwine and Escalate" do
  def text_for(keyword)
    "Parsed Modal Spell {1}{B}\nSorcery\nChoose one —\n" \
      "• Target player creates a 2/2 black Zombie creature token.\n" \
      "• Return target creature card from your graveyard to your hand.\n#{keyword}\n"
  end

  def source_for(keyword) = Magic::CardGenerator.generate(Magic::CardParser.parse(text_for(keyword)))

  it "renders Entwine as an entwine cost" do
    expect(source_for("Entwine {2}")).to include("entwine generic: 2")
  end

  it "renders Escalate as an escalate cost" do
    expect(source_for("Escalate {G}")).to include("escalate green: 1")
  end

  context "with a generated Entwine spell" do
    include_context "two player game"

    let(:card) { Card("Parsed Entwine Spell", owner: p1) }
    let!(:dead_bears) { Card("Grizzly Bears", owner: p1).tap { p1.graveyard.add(_1) } }

    before do
      unless Magic::Cards.const_defined?(:ParsedEntwineSpell)
        text = text_for("Entwine {2}").sub("Parsed Modal Spell", "Parsed Entwine Spell")
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
      p1.hand.add(card)
      go_to_main_phase!
    end

    def cast(entwine:, modes:)
      p1.add_mana(black: entwine ? 4 : 2)
      p1.cast(card: card) do |action|
        action.pay_mana(black: 1, generic: { black: 1 })
        action.pay_kicker(generic: { black: 2 }) if entwine
        modes.each { |mode, *targets| action.choose_mode(mode) { _1.targeting(*targets) } }
      end
      game.stack.resolve!
      game.settle!
    end

    let(:mode_classes) { Magic::Cards::ParsedEntwineSpell::MODES }

    it "allows only one mode without paying entwine" do
      expect do
        cast(entwine: false, modes: [[mode_classes[0], p1], [mode_classes[1], dead_bears]])
      end.to raise_error(Magic::Actions::Cast::InvalidModes, /at most 1/)
    end

    it "does every mode when entwined" do
      cast(entwine: true, modes: [[mode_classes[0], p1], [mode_classes[1], dead_bears]])

      expect(p1.creatures.map(&:name)).to include("Zombie")
      expect(p1.hand.cards).to include(dead_bears)
    end
  end
end
