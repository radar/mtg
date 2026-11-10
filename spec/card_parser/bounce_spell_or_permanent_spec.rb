# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Return target spell or nonland permanent an opponent controls to its owner's hand" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedStupor)
      text = "Parsed Stupor {1}{U}{U}\nInstant\n" \
             "Return target spell or nonland permanent an opponent controls to its owner's hand.\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def stupor_at(target)
    card = Card("Parsed Stupor", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 3)
    p1.cast(card:) do |action|
      action.pay_mana(blue: 2, generic: { blue: 1 })
      action.targeting(target)
    end
    game.stack.resolve!
    game.settle!
  end

  it "returns an opponent's permanent to its owner's hand" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    stupor_at(bears)

    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(p2.creatures).to be_empty
  end

  it "does not offer lands or your own permanents" do
    ResolvePermanent("Island", owner: p2)
    ResolvePermanent("Grizzly Bears", owner: p1)

    expect(Card("Parsed Stupor", owner: p1).target_choices).to be_empty
  end
end
