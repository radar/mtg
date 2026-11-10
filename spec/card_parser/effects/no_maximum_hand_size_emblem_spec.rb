# frozen_string_literal: true

require "spec_helper"

RSpec.describe 'You get an emblem with "You have no maximum hand size."' do
  include_context "two player game"

  let(:text) do
    "Parsed Hand Emblem {1}{U}\nSorcery\nYou get an emblem with \"You have no maximum hand size.\"\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHandEmblem)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Hand Emblem", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "removes the controller's maximum hand size" do
    p1.hand.add(card)
    p1.add_mana(blue: 2)
    p1.cast(card:) { |action| action.pay_mana(generic: { blue: 1 }, blue: 1) }
    game.stack.resolve!
    game.settle!

    expect(p1.maximum_hand_size).to be_nil
    expect(p2.maximum_hand_size).to eq(7)
  end
end
