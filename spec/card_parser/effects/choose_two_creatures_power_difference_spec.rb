# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Choose exactly two creatures you control. You draw X cards ... where X is the difference between the chosen creatures' powers." do
  include_context "two player game"

  let(:text) do
    "Parsed Even Odds {4}{G}\nSorcery\n" \
      "Choose exactly two creatures you control. You draw X cards and the chosen creatures get +X/+X and gain trample until end of turn, where X is the difference between the chosen creatures' powers.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEvenOdds)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) } # 2/2
  let!(:shinestriker) { ResolvePermanent("Shinestriker", owner: p1) } # 3/3
  let(:card) { Card("Parsed Even Odds", owner: p1) }

  def cast_it
    p1.hand.add(card)
    p1.add_mana(green: 5)
    p1.cast(card:) { _1.pay_mana(generic: { green: 4 }, green: 1) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "draws X cards and pumps both chosen creatures by X" do
    hand_size = p1.hand.cards.count
    cast_it
    game.resolve_choice!(targets: [bears, shinestriker])
    game.tick!

    expect(p1.hand.cards.count).to eq(hand_size + 1)
    expect([bears.power, bears.toughness]).to eq([3, 3])
    expect([shinestriker.power, shinestriker.toughness]).to eq([4, 4])
    expect(bears).to be_trample
    expect(shinestriker).to be_trample
  end

  it "does nothing with fewer than two creatures" do
    shinestriker.destroy!
    game.settle!
    cast_it

    expect(game.choices).to be_empty
  end

  it "rejects choosing fewer than two distinct creatures" do
    cast_it

    expect { game.resolve_choice!(targets: [bears, bears]) }
      .to raise_error(Magic::Choice::ChooseTwoCreaturesPowerDifference::InvalidChoice)
  end
end
