# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Exile any number of target players' graveyards\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Charmer {W}\nInstant\nChoose one —\n• Exile any number of target players' graveyards.\n• You gain 2 life.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCharmer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:charm) { Card("Parsed Charmer", owner: p1).tap { p1.hand.add(_1) } }

  def cast_charm(*targets)
    p1.add_mana(white: 1)
    p1.cast(card: charm) do |action|
      action.pay_mana(white: 1)
      action.choose_mode(Magic::Cards::ParsedCharmer::Mode1) { _1.targeting(*targets) }
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles every targeted graveyard" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    p2.graveyard.add(Card("Grizzly Bears", owner: p2))

    cast_charm(p1, p2)

    expect(p2.graveyard.cards).to be_empty
    expect(p1.graveyard.cards.map(&:name)).to eq(["Parsed Charmer"])
  end

  it "leaves untargeted graveyards alone" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    p2.graveyard.add(Card("Grizzly Bears", owner: p2))

    cast_charm(p2)

    expect(p2.graveyard.cards).to be_empty
    expect(p1.graveyard.cards.count).to eq(2)
  end
end
