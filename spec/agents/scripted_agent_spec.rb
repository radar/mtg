# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Agents::ScriptedAgent do
  subject(:agent) { described_class.new(answers: %w[first second third]) }

  it "answers choose_action from the queue, in order" do
    expect(agent.choose_action(nil, %w[cast_spell play_land])).to eq("first")
    expect(agent.choose_action(nil, %w[cast_spell play_land])).to eq("second")
  end

  it "answers any choose_* or resolve_choice call from the same queue" do
    expect(agent.choose_targets(nil, %w[a b])).to eq("first")
    expect(agent.choose_blockers(nil, %w[attacker])).to eq("second")
    expect(agent.resolve_choice(nil, double("choice"))).to eq("third")
  end

  it "answers questions from the queue, except mana, which it pays automatically" do
    # PickOne goes through choose_targets, so it is scripted as a list, the way target answers always were.
    agent = described_class.new(answers: [%w[a], true])

    expect(agent.answer(nil, Magic::Questions::PickOne.new(id: :t, options: %w[a b]))).to eq("a")
    expect(agent.answer(nil, Magic::Questions::ManaPayment.new(id: :mana, cost: { generic: 1 }))).to eq(:auto)
    expect(agent.answer(nil, Magic::Questions::YesNo.new(id: :kicker))).to be(true)
  end

  it "answers mana payments from its own payments: queue, then automatically" do
    agent = described_class.new(answers: [], payments: [{ green: 1 }])
    question = Magic::Questions::ManaPayment.new(id: :mana, cost: { green: 1 })

    expect(agent.answer(nil, question)).to eq(green: 1)
    expect(agent.answer(nil, question)).to eq(:auto)
  end

  it "raises once the scripted answers run out" do
    agent = described_class.new(answers: ["only"])
    agent.choose_action(nil, [])

    expect { agent.choose_action(nil, []) }.to raise_error(Magic::Agents::ScriptedAgent::OutOfAnswers)
  end
end
