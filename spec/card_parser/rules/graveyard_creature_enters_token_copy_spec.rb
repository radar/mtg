# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever one or more other creatures you control enter, if they entered or were cast from a graveyard, create a token that's a copy of one of them." do
  include_context "two player game"

  let(:text) do
    "Parsed Grave Mirror {2}{B}\nCreature — Elf Cleric\n" \
      "Whenever one or more other creatures you control enter, if they entered or were cast from a graveyard, create a token that's a copy of one of them. This ability triggers only once each turn.\n3/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedGraveMirror)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:mirror) { ResolvePermanent("Parsed Grave Mirror", owner: p1) }

  before { go_to_main_phase! }

  def rise_again(card)
    p1.graveyard.add(card)
    p1.add_mana(black: 5)
    p1.cast(card: Card("Rise Again")) do
      _1.auto_pay_mana
      _1.targeting(card)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates a token copy of a creature that enters from your graveyard" do
    rise_again(Card("Grizzly Bears"))

    bears = p1.creatures.by_name("Grizzly Bears")
    expect(bears.count).to eq(2)
    expect(bears.count(&:token?)).to eq(1)
  end

  it "triggers only once each turn" do
    rise_again(Card("Grizzly Bears"))
    rise_again(Card("Wood Elves"))

    expect(p1.creatures.by_name("Wood Elves").count).to eq(1)
  end

  it "doesn't copy a creature cast from your hand" do
    bears = Card("Grizzly Bears")
    p1.hand.add(bears)
    p1.add_mana(green: 2)
    p1.cast(card: bears) { _1.auto_pay_mana }
    game.stack.resolve!
    game.settle!

    expect(p1.creatures.by_name("Grizzly Bears").count).to eq(1)
  end

  it "doesn't copy an opponent's creature entering from their graveyard" do
    card = Card("Grizzly Bears", owner: p2)
    p2.graveyard.add(card)
    card.resolve!
    game.settle!

    expect(game.battlefield.creatures.by_name("Grizzly Bears").count).to eq(1)
  end
end
