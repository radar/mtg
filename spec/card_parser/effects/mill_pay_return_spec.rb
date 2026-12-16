# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Mill three cards. Then you may pay {1} and 3 life. If you do, put a card from among those cards into your hand." do
  include_context "two player game"
  let(:on_the_draw) { true }

  let(:text) do
    "Parsed Ripples {1}{B}\nEnchantment\n" \
      "At the beginning of your first main phase, mill three cards. Then you may pay {1} and 3 life. If you do, put a card from among those cards into your hand.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRipples)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Ripples", owner: p1)
  end

  def trigger_ripples
    go_to_main_phase!
    p1.add_mana(colorless: 1)
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "mills three, then pays {1} and 3 life to take one of them" do
    hand_before = p1.hand.cards.size
    life_before = p1.life
    trigger_ripples

    choice = game.choices.first
    expect(choice).to be_a(Magic::Choice::ReturnFromAmongPaying)
    taken = choice.choices.first
    game.resolve_choice!(target: taken)

    expect(p1.hand.cards).to include(taken)
    expect(p1.hand.cards.size).to eq(hand_before + 2) # draw step + the taken card
    expect(p1.life).to eq(life_before - 3)
    expect(p1.graveyard.cards.size).to eq(2)
  end

  it "pays nothing when no card is taken" do
    life_before = p1.life
    trigger_ripples
    game.resolve_choice!

    expect(p1.life).to eq(life_before)
    expect(p1.graveyard.cards.size).to eq(3)
  end
end
