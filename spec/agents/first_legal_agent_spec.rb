# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Agents::FirstLegalAgent do
  subject(:agent) { described_class.new }

  it "chooses the first legal action, including a pass" do
    expect(agent.choose_action(nil, %w[cast_spell play_land])).to eq("cast_spell")
    expect(agent.choose_action(nil, [nil, "cast_spell"])).to be_nil
  end

  it "chooses the first count targets" do
    expect(agent.choose_targets(nil, %w[a b c], count: 2)).to eq(%w[a b])
  end

  it "declines every block" do
    expect(agent.choose_blockers(nil, %w[attacker])).to eq({})
  end

  it "chooses the first mana payment offered" do
    expect(agent.choose_mana_payment(nil, { generic: 1 }, [{ green: 1 }, { blue: 1 }])).to eq({ green: 1 })
  end

  describe "#answer" do
    it "picks the first option, or the minimum number of options" do
      expect(agent.answer(nil, Magic::Questions::PickOne.new(id: :t, options: %w[a b]))).to eq("a")
      expect(agent.answer(nil, Magic::Questions::PickMany.new(id: :t, options: %w[a b c], min: 2, max: 3))).to eq(%w[a b])
    end

    it "pays mana automatically" do
      expect(agent.answer(nil, Magic::Questions::ManaPayment.new(id: :mana, cost: { generic: 1 }))).to eq(:auto)
    end

    it "gives the least answer for the other kinds" do
      expect(agent.answer(nil, Magic::Questions::Number.new(id: :x, min: 1, max: 5))).to eq(1)
      expect(agent.answer(nil, Magic::Questions::Distribute.new(id: :d, options: %w[a b], total: 3))).to eq("a" => 3)
      expect(agent.answer(nil, Magic::Questions::YesNo.new(id: :kicker))).to be(false)
      expect(agent.answer(nil, Magic::Questions::Order.new(id: :o, options: %w[a b]))).to eq(%w[a b])
    end
  end

  it "answers a choice through its questions (declining a \"you may\")" do
    choice = double("choice")
    allow(choice).to receive(:next_question) do |answers|
      [Magic::Choice::ACCEPT, Magic::Questions::YesNo.new(id: Magic::Choice::ACCEPT)] if answers.empty?
    end
    allow(choice).to receive(:arguments_for) { |answers| answers[Magic::Choice::ACCEPT] ? {} : :skip }

    expect(agent.resolve_choice(nil, choice)).to eq(:skip)
  end
end
